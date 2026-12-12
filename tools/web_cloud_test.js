// Test logowania w wersji Web na emulatorach Firebase (Authentication + Firestore):
// most window.rgAuth z web/shell.html, okno logowania Google (w emulatorze: strona wyboru konta),
// pobranie zapisu z chmury, wysłanie postępu przy chowaniu karty (fetch keepalive)
// i strona usun-konto.html.
//
// Uruchamia go tools/cloud_emulator_test.sh (eksport gry z konfiguracją emulatora, emulatory):
//   node tools/web_cloud_test.js <eksport Web> <katalog na zrzuty>
// Emulatory: auth 127.0.0.1:9099, firestore 127.0.0.1:8080, projekt demo-rev-garage.
// FIREBASE_SDK_DIR: katalog z plikami firebase-app.js i firebase-auth.js (paczka npm „firebase”
// 13.5.0), gdy www.gstatic.com jest niedostępny (strona pobiera z niego SDK).
// GAPI_STUB=1: atrapa gapi.iframes, gdy apis.google.com jest niedostępny (opis przy GAPI_STUB).
'use strict';
const fs = require('fs');
const http = require('http');
const path = require('path');
const pw = require('playwright');

const [buildDir, outDir] = process.argv.slice(2);
if (!buildDir || !outDir) {
	console.log('Użycie: node tools/web_cloud_test.js <eksport Web> <katalog na zrzuty>');
	process.exit(2);
}
const PROJECT = 'demo-rev-garage';
const AUTH = 'http://127.0.0.1:9099';
const FIRESTORE = 'http://127.0.0.1:8080';
const SDK_URL = 'https://www.gstatic.com/firebasejs/13.5.0/';
const SDK_DIR = process.env.FIREBASE_SDK_DIR || '';
const ROOT = path.join(__dirname, '..');
const EMAIL = 'ala@example.com';
const SEEDED_CASH = 12345;

const MIME = {
	'.html': 'text/html; charset=utf-8', '.js': 'application/javascript', '.wasm': 'application/wasm',
	'.pck': 'application/octet-stream', '.png': 'image/png', '.json': 'application/json',
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ok = 0;
let failures = 0;

function check(cond, what) {
	if (cond) { ok++; console.log('  OK  ' + what); } else { failures++; console.log('  BŁĄD ' + what); }
}

function serve(dir) {
	return new Promise((resolve) => {
		const server = http.createServer((req, res) => {
			let file = decodeURIComponent(req.url.split('?')[0]);
			if (file.endsWith('/')) file += 'index.html';
			const full = path.join(dir, path.normalize(file).replace(/^(\.\.[/\\])+/, ''));
			fs.readFile(full, (err, data) => {
				if (err) { res.writeHead(404); res.end(); return; }
				res.writeHead(200, { 'Content-Type': MIME[path.extname(full)] || 'application/octet-stream' });
				res.end(data);
			});
		});
		server.listen(0, '127.0.0.1', () => resolve(server));
	});
}

async function rest(method, url, body, token = 'owner') {
	const res = await fetch(url, {
		method, headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + token },
		body: body ? JSON.stringify(body) : undefined,
	});
	const text = await res.text();
	let json = null;
	try { json = JSON.parse(text); } catch (e) { /* pusta odpowiedź */ }
	return { status: res.status, json };
}

const docUrl = (uid) => `${FIRESTORE}/v1/projects/${PROJECT}/databases/(default)/documents/saves/${uid}`;

async function cloudCash(uid) {
	const r = await rest('GET', docUrl(uid));
	if (r.status !== 200) return null;
	return JSON.parse(r.json.fields.data.stringValue).currencies.cash;
}

// Konto „z innego telefonu” z zapisem w chmurze, zanim gra się zaloguje.
async function seedAccount() {
	await rest('DELETE', `${AUTH}/emulator/v1/projects/${PROJECT}/accounts`);
	await rest('DELETE', `${FIRESTORE}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`);
	const claims = { sub: 'g-ala', email: EMAIL, email_verified: true, name: 'Ala' };
	const r = await rest('POST', `${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=fake-api-key`, {
		postBody: 'id_token=' + encodeURIComponent(JSON.stringify(claims)) + '&providerId=google.com',
		requestUri: 'http://localhost', returnSecureToken: true,
	});
	const uid = r.json.localId;
	const payload = { version: 3, currencies: { cash: SEEDED_CASH, gems: 0, crates: 0 }, progress: { races: 12, wins: 7 } };
	const data = JSON.stringify(payload);
	await rest('PATCH', docUrl(uid), { fields: {
		data: { stringValue: data }, hash: { stringValue: 'f'.repeat(64) }, save_version: { integerValue: '3' },
		game_version: { stringValue: 'test' }, platform: { stringValue: 'Android' },
	} });
	return uid;
}

async function state(page) {
	const s = await page.evaluate(() => window.rgTestState || null);
	return s ? JSON.parse(s) : null;
}

async function waitFor(page, pred, what, timeout = 30000) {
	const end = Date.now() + timeout;
	let s = null;
	while (Date.now() < end) {
		s = await state(page);
		if (s && pred(s)) return s;
		await sleep(150);
	}
	throw new Error('nie doczekano się: ' + what + (s ? ' (chmura: ' + JSON.stringify(s.cloud) + ')' : ''));
}

async function tap(page, touch, text) {
	const s = await waitFor(page, (st) => st.targets.some((t) => t.text === text && !t.disabled), 'przycisk ' + text);
	const t = s.targets.find((x) => x.text === text && !x.disabled);
	const [x, y] = await page.evaluate((r) => {
		const c = document.getElementById('canvas');
		const b = c.getBoundingClientRect();
		return [b.left + (r[0] + r[2] / 2) * b.width / c.width, b.top + (r[1] + r[3] / 2) * b.height / c.height];
	}, t.rect);
	if (touch) await page.touchscreen.tap(x, y);
	else await page.mouse.click(x, y);
}

// Strona wyboru konta Google w emulatorze: istniejące konto z tym e-mailem.
async function pickAccount(popup) {
	await popup.waitForLoadState('domcontentloaded');
	const item = popup.locator('.js-reuse-account', { hasText: EMAIL });
	await item.first().waitFor({ timeout: 15000 });
	await item.first().click();
}

// Atrapa gapi.iframes (https://apis.google.com/js/api.js), gdy ten adres jest niedostępny
// (GAPI_STUB=1): SDK Firebase odbiera przez nią wynik okna logowania od ramki pomocniczej
// emulatora. Ta sama atrapa działa po obu stronach (strona i ramka) na zwykłym postMessage.
const GAPI_STUB = `(function () {
	var TAG = '__gapiStub';
	function Channel(win) {
		this.win = win; this.handlers = {}; this.queue = []; this.waiting = {}; this.pings = []; this.ready = false; this.seq = 0;
	}
	Channel.prototype.register = function (name, handler) {
		this.handlers[name] = handler;
		var rest = this.queue; this.queue = [];
		rest.forEach(this.receive, this);
	};
	Channel.prototype.send = function (name, payload, cb) {
		var id = ++this.seq;
		this.waiting[id] = cb;
		this.win.postMessage({ tag: TAG, kind: 'send', name: name, payload: payload, id: id }, '*');
	};
	Channel.prototype.receive = function (m) {
		if (m.kind === 'reply') { var cb = this.waiting[m.id]; delete this.waiting[m.id]; if (cb) this.call(cb, m.result); return; }
		if (m.kind === 'ready') { this.ready = true; this.pings.splice(0).forEach(function (f) { f(); }); return; }
		var h = this.handlers[m.name];
		if (!h) { this.queue.push(m); return; }
		var res = h(m.payload);
		this.win.postMessage({ tag: TAG, kind: 'reply', id: m.id, result: [res] }, '*');
	};
	// Jak gapi: wyjątek z funkcji zwrotnej nie wychodzi poza kanał (SDK po odpowiedzi
	// na webStorageSupport zawsze rzuca błąd, który prawdziwe gapi połyka).
	Channel.prototype.call = function (cb, arg) {
		try { cb(arg); } catch (e) { /* jak gapi */ }
	};
	Channel.prototype.restyle = function () { return Promise.resolve(); };
	Channel.prototype.ping = function (cb) {
		var self = this;
		return new Promise(function (resolve) {
			var done = function () { if (cb) cb(); resolve(); };
			if (self.ready) done(); else self.pings.push(done);
		});
	};
	var channels = [];
	window.addEventListener('message', function (e) {
		if (!e.data || e.data.tag !== TAG) return;
		channels.forEach(function (c) { if (c.win === e.source) c.receive(e.data); });
	});
	var parentChannel = null;
	var context = {
		open: function (opts, cb) {
			var f = document.createElement('iframe');
			f.src = opts.url;
			f.style.cssText = 'position:absolute;width:1px;height:1px;left:-9999px;top:-9999px';
			(opts.where || document.body).appendChild(f);
			var ch = new Channel(f.contentWindow);
			channels.push(ch);
			return Promise.resolve(cb ? cb(ch) : ch);
		},
		getParentIframe: function () {
			if (!parentChannel) {
				parentChannel = new Channel(window.parent);
				channels.push(parentChannel);
				window.parent.postMessage({ tag: TAG, kind: 'ready' }, '*');
			}
			return parentChannel;
		},
	};
	window.gapi = window.gapi || {};
	window.gapi.iframes = { Iframe: function () {}, CROSS_ORIGIN_IFRAMES_FILTER: function () { return true; },
		getContext: function () { return context; } };
	window.gapi.load = function (name, opts) { setTimeout(function () { (opts.callback || opts)(); }, 0); };
	var src = document.currentScript && document.currentScript.src || '';
	var cbName = (src.match(/[?&]onload=([^&]+)/) || [])[1];
	setTimeout(function () {
		if (cbName && typeof window[cbName] === 'function') window[cbName]();
		else if (typeof window.gapi_onload === 'function') window.gapi_onload();
	}, 0);
})();`;

async function routeSdk(context) {
	if (process.env.GAPI_STUB === '1') {
		await context.route('https://apis.google.com/js/api.js**', (route) =>
			route.fulfill({ status: 200, contentType: 'application/javascript', body: GAPI_STUB }));
	}
	if (!SDK_DIR) return;
	await context.route(SDK_URL + '**', (route) => {
		const file = path.join(SDK_DIR, route.request().url().slice(SDK_URL.length).split('?')[0]);
		if (!fs.existsSync(file)) return route.fulfill({ status: 404, body: '' });
		route.fulfill({ status: 200, contentType: 'application/javascript', body: fs.readFileSync(file) });
	});
}

async function gameScenario(browser, base, uid, name, touch, ctxOpts) {
	console.log(`Gra (${name}): logowanie, pobranie zapisu z chmury, wysłanie przy chowaniu karty`);
	const context = await browser.newContext(ctxOpts);
	await routeSdk(context);
	const page = await context.newPage();
	page.on('pageerror', (e) => console.log('  [strona] ' + e.message));
	await page.goto(base + '/index.html?rgtest');
	let s = await waitFor(page, (st) => st.scene.includes('main_menu') && st.cloud.status_name === 'GUEST', 'menu, gość', 60000);
	check(s.cloud.status_name === 'GUEST', 'gra startuje jako gość, logowanie dostępne');
	await tap(page, touch, 'OPCJE');
	await waitFor(page, (st) => st.scene.includes('options'), 'opcje');
	await tap(page, touch, 'ZALOGUJ SIĘ');
	await waitFor(page, (st) => st.targets.some((t) => t.text === 'ZALOGUJ PRZEZ GOOGLE'), 'okno konta');
	await sleep(400); // strefa dotyku przycisku (rgAuth.setZone) odświeża się co klatkę
	await page.screenshot({ path: path.join(outDir, `web_konto_gosc_${name}.png`) });
	const popupWait = page.waitForEvent('popup', { timeout: 15000 });
	await tap(page, touch, 'ZALOGUJ PRZEZ GOOGLE');
	const popup = await popupWait.catch(() => null);
	check(popup !== null, 'dotknięcie przycisku od razu otwiera okno logowania (bez blokady okien)');
	if (!popup) { await context.close(); return; }
	await pickAccount(popup);
	s = await waitFor(page, (st) => st.cloud.status_name === 'SYNCED', 'zalogowano i zsynchronizowano');
	check(s.cloud.email === EMAIL && s.cloud.uid === uid, 'zalogowano na konto ' + EMAIL);
	check(s.cloud.cash === SEEDED_CASH, `nowe urządzenie: postęp z chmury (gotówka ${s.cloud.cash})`);
	await sleep(500);
	await page.screenshot({ path: path.join(outDir, `web_konto_zalogowany_${name}.png`) });

	// Reset postępu (zmiana zapisu) i od razu schowanie karty: strona wysyła zapis sama (keepalive).
	await page.evaluate(() => {
		const f = window.fetch;
		window.__keepalive = [];
		window.fetch = function (u, o) {
			if (o && o.keepalive) window.__keepalive.push(String(u));
			return f.apply(this, arguments);
		};
	});
	await tap(page, touch, 'ZAMKNIJ');
	await waitFor(page, (st) => !st.targets.some((t) => t.text === 'WYLOGUJ'), 'zamknięte okno konta');
	await sleep(300);
	await tap(page, touch, 'RESET POSTĘPU');
	await waitFor(page, (st) => st.targets.some((t) => t.text === 'RESETUJ'), 'okno resetu', 5000).catch(async (e) => {
		await page.screenshot({ path: path.join(outDir, `web_blad_${name}.png`) });
		throw e;
	});
	await tap(page, touch, 'RESETUJ');
	await waitFor(page, (st) => st.cloud.cash === 0 && st.cloud.status_name === 'PENDING', 'postęp czeka na wysłanie', 5000);
	const st0 = await page.evaluate(() => window.rgAuth.state());
	check(JSON.parse(st0).pending === true, 'strona ma przygotowany zapis do wysłania');
	await page.evaluate(() => {
		Object.defineProperty(document, 'visibilityState', { value: 'hidden', configurable: true });
		document.dispatchEvent(new Event('visibilitychange'));
	});
	const end = Date.now() + 8000;
	let cash = null;
	while (Date.now() < end && cash !== 0) { cash = await cloudCash(uid); await sleep(200); }
	const ka = await page.evaluate(() => window.__keepalive);
	check(ka.some((u) => u.endsWith('/documents:commit')), 'przy chowaniu karty zapis poszedł przez fetch keepalive');
	check(cash === 0, 'chmura ma postęp po resecie (gotówka 0)');
	await page.evaluate(() => {
		Object.defineProperty(document, 'visibilityState', { value: 'visible', configurable: true });
		document.dispatchEvent(new Event('visibilitychange'));
	});
	s = await waitFor(page, (st) => ['SYNCED', 'CHOICE', 'OFFLINE'].includes(st.cloud.status_name) && st.cloud.status_name !== 'PENDING',
		'stan po powrocie na kartę', 10000);
	check(s.cloud.status_name === 'SYNCED', 'po powrocie na kartę: zapisane, bez konfliktu (' + s.cloud.status_name + ')');
	await context.close();
}

async function deletePageScenario(browser, base, uid) {
	console.log('Strona usun-konto.html: logowanie i usunięcie konta z zapisem');
	const context = await browser.newContext({ viewport: { width: 420, height: 860 }, deviceScaleFactor: 2 });
	await routeSdk(context);
	const page = await context.newPage();
	page.on('pageerror', (e) => console.log('  [strona] ' + e.message));
	await page.goto(base + '/usun-konto.html');
	await page.locator('#login:not([disabled])').waitFor({ timeout: 20000 });
	await page.screenshot({ path: path.join(outDir, 'web_usun_konto.png'), fullPage: true });
	const popupWait = page.waitForEvent('popup', { timeout: 15000 });
	await page.click('#login');
	const popup = await popupWait.catch(() => null);
	check(popup !== null, 'przycisk otwiera okno logowania');
	if (!popup) { await context.close(); return; }
	await pickAccount(popup);
	await page.locator('#step-confirm:not([hidden])').waitFor({ timeout: 15000 });
	check((await page.textContent('#who')) === EMAIL, 'strona pokazuje zalogowane konto');
	check(await cloudCash(uid) !== null, 'przed usunięciem zapis jest w chmurze');
	await page.click('#delete');
	await page.waitForFunction(() => ['ok', 'err'].includes(document.getElementById('status').className), null, { timeout: 15000 });
	const status = await page.textContent('#status');
	check(status.startsWith('Gotowe'), 'komunikat: ' + status);
	const doc = await rest('GET', docUrl(uid));
	check(doc.status === 404, 'zapis w chmurze usunięty (' + doc.status + ')');
	const look = await rest('POST', `${AUTH}/identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts:lookup`, { localId: [uid] });
	check(look.status === 200 && !(look.json.users || []).length, 'konto w Firebase Authentication usunięte');
	await page.screenshot({ path: path.join(outDir, 'web_usun_konto_gotowe.png'), fullPage: true });
	await context.close();
}

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	for (const f of ['prywatnosc.html', 'usun-konto.html']) fs.copyFileSync(path.join(ROOT, 'web', f), path.join(buildDir, f));
	fs.writeFileSync(path.join(buildDir, 'firebase-config.json'), JSON.stringify({
		apiKey: 'fake-api-key', authDomain: 'localhost', projectId: PROJECT, appId: '1:1:web:1',
		emulator: { auth: AUTH, firestore: FIRESTORE },
	}));
	const server = await serve(buildDir);
	const base = `http://127.0.0.1:${server.address().port}`;
	const chromium = await pw.chromium.launch();
	const webkit = await pw.webkit.launch().catch(() => null);
	try {
		let uid = await seedAccount();
		await gameScenario(chromium, base, uid, 'chrome', false, { viewport: { width: 1280, height: 720 } });
		if (webkit) {
			uid = await seedAccount();
			await gameScenario(webkit, base, uid, 'iphone', true, { ...pw.devices['iPhone 15 landscape'] });
		} else {
			console.log('  (WebKit niedostępny: scenariusz iPhone pominięty)');
		}
		uid = await seedAccount();
		await deletePageScenario(chromium, base, uid);
	} catch (e) {
		failures++;
		console.log('  BŁĄD ' + e.message);
	} finally {
		await chromium.close();
		if (webkit) await webkit.close();
		server.close();
	}
	console.log(`Web + emulator Firebase: ${ok} OK, ${failures} błędów`);
	process.exit(failures ? 1 : 0);
})();

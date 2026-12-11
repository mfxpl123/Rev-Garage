#!/usr/bin/env node
// Test układu wersji Web w przeglądarkach (Playwright): WebKit z emulacją iPhone'a i iPada
// (poziomo, pionowo i obrót) oraz Chromium przy 16:9, 4:3 i 20:9.
//
// Użycie:
//   node tools/web_layout_test.js <katalog z eksportem Web> <katalog na zrzuty> [filtr scenariuszy]
//   np. node tools/web_layout_test.js build/web /tmp/zrzuty iphone
// Potrzebne: pakiet playwright z przeglądarkami chromium i webkit.
//
// Dla każdego scenariusza: menu → WYŚCIG → garaż → DRAG → wyścig (instrukcja przed pierwszym
// wyścigiem, burnout, odliczanie, jazda) → pauza, z dotykiem tam, gdzie urządzenie go ma. Strona dostaje ?rgtest (hak web_test_hook.gd podaje położenie
// przycisków i wynik audytu układu) i opcjonalnie ?rgsafe (udawane wcięcia telefonu w px CSS).
// Na każdym ekranie sprawdzamy:
//   - strona się nie przewija i nie jest szersza ani wyższa niż okno,
//   - canvas leży w całości w widocznym obszarze i ma piksele = rozmiar CSS × devicePixelRatio,
//   - audyt Godota (LayoutAudit): nic poza ekranem, przyciski w bezpiecznej strefie, bez nakładania,
//   - w pionie na urządzeniu dotykowym widać planszę „Obróć telefon poziomo”.
// Kod wyjścia 1, jeśli którykolwiek warunek nie jest spełniony.
'use strict';
const fs = require('fs');
const http = require('http');
const path = require('path');
const pw = require('playwright');

const [buildDir, outDir, filter] = process.argv.slice(2);
if (!buildDir || !outDir) {
	console.error('Użycie: node tools/web_layout_test.js <eksport Web> <katalog na zrzuty> [filtr]');
	process.exit(2);
}
fs.mkdirSync(outDir, { recursive: true });

// iPhone 15: wcięcia w poziomie 59 px z obu stron i 21 px pasek gestów (px CSS).
const IPHONE_SAFE = '59,0,59,21';
// iPad bez wcięcia na kamerę: tylko pasek gestów u dołu.
const IPAD_SAFE = '0,0,0,20';

const SCENARIOS = [
	{ name: 'iphone15_poziomo', browser: 'webkit', device: 'iPhone 15 landscape', safe: IPHONE_SAFE, bars: true },
	{ name: 'iphone15_obrot', browser: 'webkit', device: 'iPhone 15', safe: IPHONE_SAFE, rotate: true },
	{ name: 'iphone15_obrot_bez_wciec', browser: 'webkit', device: 'iPhone 15', rotate: true },
	{ name: 'ipad_poziomo', browser: 'webkit', device: 'iPad (gen 11) landscape', safe: IPAD_SAFE },
	{ name: 'ipad_obrot', browser: 'webkit', device: 'iPad (gen 11)', safe: IPAD_SAFE, rotate: true },
	{ name: 'ipad_pro_poziomo', browser: 'webkit', device: 'iPad Pro 11 landscape', safe: IPAD_SAFE },
	{ name: 'chrome_16x9', browser: 'chromium', viewport: [1280, 720], dpr: 1 },
	{ name: 'chrome_4x3', browser: 'chromium', viewport: [1024, 768], dpr: 1 },
	{ name: 'chrome_20x9', browser: 'chromium', viewport: [960, 432], dpr: 2.5, touch: true, safe: '32,0,0,0' },
];

const MIME = {
	'.html': 'text/html; charset=utf-8', '.js': 'application/javascript', '.wasm': 'application/wasm',
	'.pck': 'application/octet-stream', '.png': 'image/png', '.json': 'application/json',
};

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

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let failures = 0;

function fail(scn, shot, msg) {
	failures++;
	console.log(`  BŁĄD [${scn}/${shot}] ${msg}`);
}

async function state(page) {
	const s = await page.evaluate(() => window.rgTestState || null);
	return s ? JSON.parse(s) : null;
}

async function waitFor(page, pred, what, timeout = 20000) {
	const end = Date.now() + timeout;
	while (Date.now() < end) {
		const s = await state(page);
		if (s && pred(s)) return s;
		await sleep(150);
	}
	throw new Error('nie doczekano się: ' + what);
}

// Środek przycisku w px CSS (prostokąt z gry jest w pikselach canvasu).
async function cssCenter(page, rect) {
	return page.evaluate((r) => {
		const c = document.getElementById('canvas');
		const b = c.getBoundingClientRect();
		const sx = b.width / c.width, sy = b.height / c.height;
		return [b.left + (r[0] + r[2] / 2) * sx, b.top + (r[1] + r[3] / 2) * sy];
	}, rect);
}

async function tap(page, touch, s, match, what) {
	const t = s.targets.find(match);
	if (!t) throw new Error('brak przycisku: ' + what + ' (są: ' + s.targets.map((x) => x.text || x.path).join(', ') + ')');
	const [x, y] = await cssCenter(page, t.rect);
	if (touch) await page.touchscreen.tap(x, y);
	else await page.mouse.click(x, y);
}

// Czy bieżący scenariusz ma ekran dotykowy (ustawia run()).
let curTouch = false;

// Sprawdzenie strony i gry na bieżącym ekranie + zrzut.
async function check(page, scn, shot, opts = {}) {
	// Kilka klatek na ułożenie po zmianie (rozmiar, wcięcia).
	await sleep(opts.wait ?? 700);
	const s = await state(page);
	const p = await page.evaluate(() => {
		const c = document.getElementById('canvas');
		const b = c.getBoundingClientRect();
		const rot = document.getElementById('rg-rotate');
		const se = document.scrollingElement || document.documentElement;
		return {
			inner: [innerWidth, innerHeight], scroll: [scrollX, scrollY, se.scrollLeft, se.scrollTop],
			doc: [se.scrollWidth, se.scrollHeight], canvas: [b.left, b.top, b.width, b.height],
			px: [c.width, c.height], dpr: devicePixelRatio, rotate: rot ? getComputedStyle(rot).display !== 'none' : false,
			vv: window.visualViewport ? [visualViewport.width, visualViewport.height, visualViewport.scale] : null,
		};
	});
	const file = path.join(outDir, `${scn}_${shot}.png`);
	const png = await page.screenshot({ path: file });
	// Obraz gry ma wypełniać canvas: czysto czarna krawędź = Godot narysował obraz w złym
	// prostokącie (np. po obrocie ze starymi liczbami skalowania). Tła gry nie są czysto czarne.
	const bars = opts.portrait ? [] : await page.evaluate(async (b64) => {
		const img = new Image();
		img.src = 'data:image/png;base64,' + b64;
		await img.decode();
		const c = document.createElement('canvas');
		c.width = img.width;
		c.height = img.height;
		const g = c.getContext('2d', { willReadFrequently: true });
		g.drawImage(img, 0, 0);
		const lines = { lewa: [2, 0, 1, img.height], prawa: [img.width - 3, 0, 1, img.height],
			'góra': [0, 2, img.width, 1], 'dół': [0, img.height - 3, img.width, 1] };
		const out = [];
		for (const [side, r] of Object.entries(lines)) {
			const d = g.getImageData(...r).data;
			let black = 0;
			for (let i = 0; i < d.length; i += 4) if (d[i] <= 4 && d[i + 1] <= 4 && d[i + 2] <= 4) black++;
			if (black / (d.length / 4) >= 0.98) out.push(side);
		}
		return out;
	}, png.toString('base64'));
	if (bars.length) fail(scn, shot, `czarny pas przy krawędzi (${bars.join(', ')}): obraz gry nie wypełnia canvasu`);
	// Widoczny obszar: okno przycięte do visualViewport (pasek Safari może zasłaniać dół strony).
	const iw = p.vv ? Math.min(p.inner[0], p.vv[0]) : p.inner[0];
	const ih = p.vv ? Math.min(p.inner[1], p.vv[1]) : p.inner[1];
	const [cl, ct, cw, ch] = p.canvas;
	if (p.scroll.some((v) => v !== 0)) fail(scn, shot, `strona przewinięta: ${p.scroll}`);
	if (p.doc[0] > p.inner[0] + 0.5 || p.doc[1] > p.inner[1] + 0.5) fail(scn, shot, `strona większa niż okno: ${p.doc} > ${p.inner}`);
	if (cl < -0.5 || ct < -0.5 || cl + cw > iw + 0.5 || ct + ch > ih + 0.5) fail(scn, shot, `canvas poza widocznym obszarem: ${p.canvas}, widać ${iw}x${ih}`);
	if (iw - cw > 1.5 || ih - ch > 1.5) fail(scn, shot, `canvas nie wypełnia widocznego obszaru: ${p.canvas}, widać ${iw}x${ih}`);
	if (Math.abs(p.px[0] - Math.round(cw * p.dpr)) > 1 || Math.abs(p.px[1] - Math.round(ch * p.dpr)) > 1)
		fail(scn, shot, `piksele canvasu ${p.px} ≠ ${cw}x${ch} × ${p.dpr}`);
	if (opts.portrait) {
		if (!p.rotate) fail(scn, shot, 'w pionie brak planszy „Obróć telefon poziomo”');
	} else {
		if (p.rotate) fail(scn, shot, 'plansza obrotu widoczna w poziomie');
		if (!s) fail(scn, shot, 'brak stanu gry (rgTestState)');
		else {
			if (s.window[0] !== p.px[0] || s.window[1] !== p.px[1]) fail(scn, shot, `okno gry ${s.window} ≠ canvas ${p.px}`);
			for (const msg of s.issues) fail(scn, shot, 'UKŁAD: ' + msg);
			// Na ekranie dotykowym każdy przycisk ma co najmniej 44 px CSS wysokości (44 pt na
			// iPhonie), a przycisk bez napisu także szerokości. Liczone niezależnie od gry:
			// piksele canvasu / devicePixelRatio.
			if (curTouch) {
				let low = Infinity;
				for (const t of s.targets.filter((x) => x.button)) {
					const [w, h] = t.size.map((v) => v / p.dpr);
					low = Math.min(low, h);
					if (h < 43.5 || (t.icon_only && w < 43.5))
						fail(scn, shot, `przycisk za mały do dotyku: ${t.text || t.path} ${w.toFixed(1)}x${h.toFixed(1)} px CSS`);
				}
				if (low < Infinity) opts.lowest = low;
				// Pedały i przyciski deski: obszar dotyku (hit) co najmniej 44 px CSS w obu wymiarach.
				for (const t of s.targets.filter((x) => x.pad && x.hit)) {
					const [w, h] = [t.hit[2] / p.dpr, t.hit[3] / p.dpr];
					if (w < 43.5 || h < 43.5)
						fail(scn, shot, `obszar dotyku za mały: ${t.path} ${w.toFixed(1)}x${h.toFixed(1)} px CSS`);
				}
			}
		}
	}
	let info = s ? `widok ${s.view.map(Math.round).join('x')}, skala ${s.scale}, powiększenie ${s.zoom}, wcięcia ${s.insets}` : '';
	if (opts.lowest) info += `, najniższy przycisk ${opts.lowest.toFixed(1)} px CSS`;
	console.log(`  ${shot}: okno ${iw}x${ih} @${p.dpr}, canvas ${p.px.join('x')} ${info}`);
	return s;
}

async function rotateTo(page, landscape) {
	const v = page.viewportSize();
	const [a, b] = [Math.max(v.width, v.height), Math.min(v.width, v.height)];
	await page.setViewportSize(landscape ? { width: a, height: b } : { width: b, height: a });
	await page.evaluate(() => window.dispatchEvent(new Event('orientationchange')));
}

async function run(browsers, scn, base) {
	let opts;
	if (scn.device) {
		opts = { ...pw.devices[scn.device] };
		delete opts.defaultBrowserType;
	} else {
		opts = { viewport: { width: scn.viewport[0], height: scn.viewport[1] }, deviceScaleFactor: scn.dpr };
		if (scn.touch) Object.assign(opts, { hasTouch: true, isMobile: true });
	}
	const touch = !!opts.hasTouch;
	curTouch = touch;
	const ctx = await browsers[scn.browser].newContext(opts);
	// Udawany pasek Safari zasłaniający dół strony: visualViewport niższy o window.rgFakeBar px,
	// okno (układ strony) bez zmian. Tak zachowuje się pływający pasek w nowszym Safari.
	await ctx.addInitScript(() => {
		const vv = window.visualViewport;
		if (!vv) return;
		const desc = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(vv), 'height');
		Object.defineProperty(vv, 'height', { get() { return desc.get.call(vv) - (window.rgFakeBar || 0); } });
	});
	const page = await ctx.newPage();
	page.on('pageerror', (e) => fail(scn.name, 'strona', 'wyjątek JS: ' + e.message));
	page.on('console', (m) => {
		if (m.type() === 'error' && !/glBlitFramebuffer|WebGL: INVALID_OPERATION/.test(m.text()))
			console.log('  konsola: ' + m.text().slice(0, 200));
	});
	console.log(`${scn.name} (${scn.browser}, ${scn.device || scn.viewport.join('x') + '@' + scn.dpr})`);
	const q = '?rgtest=1' + (scn.safe ? '&rgsafe=' + scn.safe : '');
	await page.goto(base + 'index.html' + q);
	await page.waitForFunction(() => !document.getElementById('status'), null, { timeout: 120000 });
	await waitFor(page, (s) => /main_menu/.test(s.scene), 'menu');
	if (scn.rotate) {
		await check(page, scn.name, 'pion_menu', { portrait: true, wait: 1500 });
		await rotateTo(page, true);
	}
	let s = await check(page, scn.name, 'menu', { wait: 1500 });
	if (scn.bars) {
		// Paski Safari: najpierw okno niższe o 50 px (pasek adresu w układzie strony),
		// potem pasek zasłaniający 44 px u dołu (tylko visualViewport), na koniec bez pasków.
		const v = page.viewportSize();
		await page.setViewportSize({ width: v.width, height: v.height - 50 });
		await check(page, scn.name, 'menu_pasek_adresu');
		await page.setViewportSize(v);
		await page.evaluate(() => { window.rgFakeBar = 44; window.visualViewport.dispatchEvent(new Event('resize')); });
		await check(page, scn.name, 'menu_pasek_dolny');
		await page.evaluate(() => { window.rgFakeBar = 0; window.visualViewport.dispatchEvent(new Event('resize')); });
		s = await check(page, scn.name, 'menu_bez_paskow');
	}
	await tap(page, touch, s, (t) => /WYŚCIG/.test(t.text), 'WYŚCIG');
	s = await waitFor(page, (x) => /garage/.test(x.scene), 'garaż');
	s = await check(page, scn.name, 'garaz');
	await tap(page, touch, s, (t) => /DRAG/.test(t.text), 'DRAG');
	await waitFor(page, (x) => /race\.tscn/.test(x.scene), 'wyścig');
	// Pierwszy wyścig (nowy zapis): przed startem otwiera się okno instrukcji, zamyka je OK.
	s = await waitFor(page, (x) => x.race && x.race.help, 'okno instrukcji', 10000);
	s = await check(page, scn.name, 'instrukcja');
	await tap(page, touch, s, (t) => /HelpOk$/.test(t.path), 'OK w instrukcji');
	await waitFor(page, (x) => x.race && !x.race.help, 'zamknięcie instrukcji', 5000);
	await sleep(500);
	// Burnout: gaz + hamulec z klawiatury (dym spod kół, deska w ruchu).
	await page.keyboard.down('ArrowUp');
	await page.keyboard.down('ArrowDown');
	s = await check(page, scn.name, 'wyscig', { wait: 1200 });
	await page.keyboard.up('ArrowDown');
	await page.keyboard.up('ArrowUp');
	// Jazda: sprzęgło (podjazd i choinka), gaz, start na zielonym, zmiany biegów z klawiatury.
	await page.keyboard.down('Space');
	await waitFor(page, (x) => x.race && x.race.phase >= 3, 'odliczanie', 10000);
	await page.keyboard.down('ArrowUp');
	await check(page, scn.name, 'start', { wait: 300 });
	await waitFor(page, (x) => x.race && x.race.phase >= 4, 'zielone', 5000);
	await page.keyboard.up('Space');
	// BIEG + przy obrotach zmiany biegu (jak diody nad obrotomierzem), do 3. biegu;
	// zrzut w trakcie jazdy, gdy na 3. biegu zapalają się diody (4. bieg to już okolice mety).
	for (let g = 1; g < 3; g++) {
		// Obroty z prędkości kół (jak boty): przy starcie silnik jest na odcięciu, zanim auto
		// ruszy. BIEG + w trakcie zmiany biegu nic nie robi.
		await waitFor(page, (x) => x.race && x.race.gear >= g && !x.race.shifting && x.race.drive_rpm >= x.race.shift_rpm - 150, `obroty na ${g}. biegu`, 15000);
		await page.keyboard.press('ArrowRight');
		await waitFor(page, (x) => x.race && x.race.gear > g, `bieg ${g + 1}`, 5000);
	}
	// Obroty silnika tuż po zmianie biegu jeszcze opadają, więc też obroty z prędkości kół.
	const leds = (x) => x.race && x.race.gear >= 3 && !x.race.shifting && x.race.kmh > 60
		&& Math.min(x.race.rpm, x.race.drive_rpm) >= x.race.shift_rpm - 1000;
	await waitFor(page, leds, 'diody na 3. biegu', 15000);
	s = await check(page, scn.name, 'jazda', { wait: 0 });
	if (s && !(s.race && s.race.phase === 4 && s.race.gear >= 3 && s.race.kmh > 60))
		fail(scn.name, 'jazda', `auto nie jedzie: ${JSON.stringify(s.race)}`);
	await page.keyboard.up('ArrowUp');
	await tap(page, touch, s, (t) => /PauseButton$/.test(t.path), 'pauza');
	await waitFor(page, (x) => x.targets.some((t) => /WZNÓW/.test(t.text)), 'okno pauzy');
	await check(page, scn.name, 'pauza');
	if (scn.bars) {
		// Obrót o 180°: rozmiar ten sam, wcięcie przechodzi na drugą stronę (tu: tylko z prawej).
		// Gra dostaje to przez window.rgOnLayout, bez zdarzenia zmiany rozmiaru.
		const before = (await state(page)).insets;
		await page.evaluate(() => { window.rgForceSafe = [0, 0, 59, 21]; });
		const s2 = await check(page, scn.name, 'pauza_wciecie_z_prawej', { wait: 1500 });
		if (s2 && !(s2.insets[2] >= 59 && s2.insets[0] < before[0]))
			fail(scn.name, 'pauza_wciecie_z_prawej', `wcięcia nie przeszły na prawą stronę: ${before} → ${s2.insets}`);
	}
	if (scn.rotate) {
		// Obrót do pionu w trakcie pauzy i z powrotem: okno pauzy dalej na środku.
		await rotateTo(page, false);
		await check(page, scn.name, 'pion_pauza', { portrait: true, wait: 1200 });
		await rotateTo(page, true);
		await check(page, scn.name, 'pauza_po_obrocie', { wait: 1200 });
	}
	await ctx.close();
}

(async () => {
	const server = await serve(path.resolve(buildDir));
	const base = `http://127.0.0.1:${server.address().port}/`;
	const list = SCENARIOS.filter((s) => !filter || s.name.includes(filter));
	const browsers = {};
	for (const name of new Set(list.map((s) => s.browser))) browsers[name] = await pw[name].launch();
	for (const scn of list) {
		try {
			await run(browsers, scn, base);
		} catch (e) {
			fail(scn.name, 'przebieg', e.message);
		}
	}
	for (const b of Object.values(browsers)) await b.close();
	server.close();
	console.log(failures ? `Problemy: ${failures}` : 'Wszystko w porządku.');
	process.exit(failures ? 1 : 0);
})();

class_name RivalTable
extends RefCounted
## WYGENEROWANE przez tools/balance_sim.gd (tryb --calibrate). Nie edytuj ręcznie.
##
## Każdy poziom rywala: auto, punkty ulepszeń (PartsDB.spread) i mnożnik momentu
## dobrane tak, żeby mediana czasu rywala (od zielonego, z reakcją) wypadła na TARGETS.

const TARGETS: Array[float] = [
	17.80,  # poziom 1
	17.45,  # poziom 2
	17.10,  # poziom 3
	16.75,  # poziom 4
	16.40,  # poziom 5
	16.05,  # poziom 6
	15.70,  # poziom 7
	15.35,  # poziom 8
	15.10,  # poziom 9
	14.85,  # poziom 10
	14.60,  # poziom 11
	14.35,  # poziom 12
	14.10,  # poziom 13
	13.85,  # poziom 14
	13.60,  # poziom 15
	13.35,  # poziom 16
	13.15,  # poziom 17
	12.95,  # poziom 18
	12.75,  # poziom 19
	12.55,  # poziom 20
	12.35,  # poziom 21
	12.15,  # poziom 22
	11.95,  # poziom 23
	11.75,  # poziom 24
	11.55,  # poziom 25
	11.35,  # poziom 26
	11.15,  # poziom 27
	10.95,  # poziom 28
	10.75,  # poziom 29
	10.55,  # poziom 30
]

## Poziom rywala -> [model, punkty ulepszeń, mnożnik momentu].
const LEVELS: Array = [
	["hayate_kei", 0, 0.717],  # poziom 1
	["hayate_kei", 0, 0.756],  # poziom 2
	["hayate_kei", 0, 0.803],  # poziom 3
	["hayate_kei", 0, 0.850],  # poziom 4
	["hayate_kei", 0, 0.912],  # poziom 5
	["hayate_kei", 0, 0.990],  # poziom 6
	["hayate_kei", 2, 1.006],  # poziom 7
	["hayate_kei", 7, 1.012],  # poziom 8
	["hayate_kei", 8, 1.010],  # poziom 9
	["hayate_kei", 12, 1.004],  # poziom 10
	["hayate_kei", 14, 1.031],  # poziom 11
	["hayate_kei", 17, 1.023],  # poziom 12
	["hayate_kei", 22, 1.005],  # poziom 13
	["hayate_kei", 27, 1.004],  # poziom 14
	["hayate_kei", 29, 1.012],  # poziom 15
	["hayate_r", 0, 0.873],  # poziom 16
	["hayate_r", 0, 0.924],  # poziom 17
	["hayate_r", 0, 0.971],  # poziom 18
	["hayate_r", 0, 1.015],  # poziom 19
	["hayate_r", 6, 1.008],  # poziom 20
	["hayate_r", 12, 1.002],  # poziom 21
	["hayate_r", 17, 1.004],  # poziom 22
	["hayate_r", 23, 1.002],  # poziom 23
	["hayate_r", 29, 1.005],  # poziom 24
	["kagero_rs", 19, 1.001],  # poziom 25
	["kagero_rs", 25, 1.013],  # poziom 26
	["kagero_rs", 32, 1.005],  # poziom 27
	["raiden_gts", 13, 1.010],  # poziom 28
	["raiden_gts", 19, 1.008],  # poziom 29
	["raiden_gts", 22, 1.008],  # poziom 30
]

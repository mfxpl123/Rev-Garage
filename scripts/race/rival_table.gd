class_name RivalTable
extends RefCounted
## WYGENEROWANE przez tools/balance_sim.gd (tryb --calibrate). Nie edytuj ręcznie.
##
## Każdy poziom rywala: auto, punkty ulepszeń (PartsDB.spread) i mnożnik momentu
## dobrane tak, żeby mediana czasu rywala (od zielonego, z reakcją) wypadła na TARGETS.
## Ostatni poziom tabeli to najwyższy poziom rywala w grze.

const TARGETS: Array[float] = [
	17.300,  # poziom 1
	16.938,  # poziom 2
	16.577,  # poziom 3
	16.215,  # poziom 4
	15.853,  # poziom 5
	15.492,  # poziom 6
	15.130,  # poziom 7
	14.777,  # poziom 8
	14.425,  # poziom 9
	14.283,  # poziom 10
	14.140,  # poziom 11
	13.990,  # poziom 12
	13.840,  # poziom 13
	13.692,  # poziom 14
	13.545,  # poziom 15
	13.445,  # poziom 16
	13.345,  # poziom 17
	13.260,  # poziom 18
	13.175,  # poziom 19
	13.117,  # poziom 20
	13.060,  # poziom 21
	13.000,  # poziom 22
	12.940,  # poziom 23
	12.932,  # poziom 24
	12.923,  # poziom 25
	12.915,  # poziom 26
	12.907,  # poziom 27
	12.898,  # poziom 28
	12.890,  # poziom 29
	12.882,  # poziom 30
	12.873,  # poziom 31
	12.865,  # poziom 32
	12.857,  # poziom 33
	12.848,  # poziom 34
	12.840,  # poziom 35
	12.753,  # poziom 36
	12.667,  # poziom 37
	12.580,  # poziom 38
	12.425,  # poziom 39
	12.270,  # poziom 40
	12.185,  # poziom 41
	12.100,  # poziom 42
	12.002,  # poziom 43
	11.905,  # poziom 44
	11.845,  # poziom 45
	11.785,  # poziom 46
	11.742,  # poziom 47
	11.700,  # poziom 48
	11.660,  # poziom 49
	11.620,  # poziom 50
	11.590,  # poziom 51
	11.560,  # poziom 52
	11.540,  # poziom 53
	11.520,  # poziom 54
	11.515,  # poziom 55
	11.510,  # poziom 56
	11.505,  # poziom 57
	11.500,  # poziom 58
	11.495,  # poziom 59
	11.490,  # poziom 60
	11.485,  # poziom 61
	11.480,  # poziom 62
	11.475,  # poziom 63
	11.470,  # poziom 64
	11.465,  # poziom 65
	11.460,  # poziom 66
	11.455,  # poziom 67
	11.450,  # poziom 68
	11.375,  # poziom 69
	11.300,  # poziom 70
	11.225,  # poziom 71
	11.075,  # poziom 72
	10.925,  # poziom 73
	10.820,  # poziom 74
	10.715,  # poziom 75
	10.640,  # poziom 76
	10.565,  # poziom 77
	10.520,  # poziom 78
	10.475,  # poziom 79
	10.428,  # poziom 80
	10.380,  # poziom 81
	10.340,  # poziom 82
	10.300,  # poziom 83
	10.265,  # poziom 84
	10.230,  # poziom 85
	10.195,  # poziom 86
	10.160,  # poziom 87
	10.151,  # poziom 88
	10.143,  # poziom 89
	10.134,  # poziom 90
	10.126,  # poziom 91
	10.117,  # poziom 92
	10.109,  # poziom 93
	10.100,  # poziom 94
	10.091,  # poziom 95
	10.083,  # poziom 96
	10.074,  # poziom 97
	10.066,  # poziom 98
	10.057,  # poziom 99
	10.049,  # poziom 100
	10.040,  # poziom 101
]

## Poziom rywala -> [model, punkty ulepszeń, mnożnik momentu].
const LEVELS: Array = [
	["hayate_epr", 0, 0.662],  # poziom 1
	["hayate_epr", 0, 0.693],  # poziom 2
	["hayate_epr", 0, 0.732],  # poziom 3
	["hayate_epr", 0, 0.799],  # poziom 4
	["hayate_epr", 0, 0.857],  # poziom 5
	["hayate_epr", 0, 0.939],  # poziom 6
	["hayate_epr", 0, 1.002],  # poziom 7
	["hayate_epr", 2, 1.001],  # poziom 8
	["hayate_epr", 7, 1.010],  # poziom 9
	["hayate_epr", 7, 1.031],  # poziom 10
	["hayate_epr", 9, 1.005],  # poziom 11
	["hayate_epr", 11, 1.019],  # poziom 12
	["hayate_epr", 14, 1.011],  # poziom 13
	["hayate_epr", 16, 1.004],  # poziom 14
	["hayate_epr", 19, 1.005],  # poziom 15
	["hayate_epr", 21, 1.005],  # poziom 16
	["hayate_epr", 22, 1.015],  # poziom 17
	["hayate_epr", 24, 1.009],  # poziom 18
	["hayate_epr", 25, 1.037],  # poziom 19
	["hayate_epr", 27, 1.015],  # poziom 20
	["hayate_epr", 28, 1.019],  # poziom 21
	["hayate_epr", 30, 1.001],  # poziom 22
	["hayate_epr", 32, 1.004],  # poziom 23
	["hayate_epr", 32, 1.046],  # poziom 24
	["hayate_epr", 32, 1.053],  # poziom 25
	["hayate_epr", 32, 1.074],  # poziom 26
	["hayate_epr", 32, 1.087],  # poziom 27
	["hayate_epr", 32, 1.091],  # poziom 28
	["hayate_epr", 32, 1.149],  # poziom 29
	["hayate_epr", 32, 1.149],  # poziom 30
	["hayate_epr", 32, 1.149],  # poziom 31
	["hayate_epr", 32, 1.149],  # poziom 32
	["hayate_epr", 32, 1.149],  # poziom 33
	["hayate_epr", 33, 1.002],  # poziom 34
	["hayate_epr", 33, 1.005],  # poziom 35
	["kessler_k140", 0, 0.932],  # poziom 36
	["kessler_k140", 0, 0.951],  # poziom 37
	["kessler_k140", 0, 0.971],  # poziom 38
	["kessler_k140", 0, 1.012],  # poziom 39
	["kessler_k140", 5, 1.004],  # poziom 40
	["kessler_k140", 7, 1.013],  # poziom 41
	["kessler_k140", 9, 1.008],  # poziom 42
	["kessler_k140", 14, 1.004],  # poziom 43
	["kessler_k140", 16, 1.002],  # poziom 44
	["kessler_k140", 18, 1.001],  # poziom 45
	["kessler_k140", 21, 1.009],  # poziom 46
	["kessler_k140", 22, 1.002],  # poziom 47
	["kessler_k140", 23, 1.005],  # poziom 48
	["kessler_k140", 25, 1.001],  # poziom 49
	["kessler_k140", 27, 1.005],  # poziom 50
	["kessler_k140", 28, 1.005],  # poziom 51
	["kessler_k140", 28, 1.013],  # poziom 52
	["kessler_k140", 29, 1.002],  # poziom 53
	["kessler_k140", 29, 1.006],  # poziom 54
	["kessler_k140", 30, 1.001],  # poziom 55
	["kessler_k140", 30, 1.002],  # poziom 56
	["kessler_k140", 30, 1.003],  # poziom 57
	["kessler_k140", 30, 1.004],  # poziom 58
	["kessler_k140", 30, 1.005],  # poziom 59
	["kessler_k140", 30, 1.006],  # poziom 60
	["kessler_k140", 30, 1.008],  # poziom 61
	["kessler_k140", 30, 1.009],  # poziom 62
	["kessler_k140", 31, 1.002],  # poziom 63
	["kessler_k140", 31, 1.003],  # poziom 64
	["kessler_k140", 31, 1.004],  # poziom 65
	["kessler_k140", 31, 1.005],  # poziom 66
	["kessler_k140", 32, 1.001],  # poziom 67
	["kessler_k140", 33, 1.002],  # poziom 68
	["falke_r9rs", 0, 0.928],  # poziom 69
	["falke_r9rs", 0, 0.943],  # poziom 70
	["falke_r9rs", 0, 0.967],  # poziom 71
	["falke_r9rs", 0, 1.010],  # poziom 72
	["falke_r9rs", 4, 1.004],  # poziom 73
	["falke_r9rs", 7, 1.013],  # poziom 74
	["falke_r9rs", 10, 1.003],  # poziom 75
	["falke_r9rs", 14, 1.005],  # poziom 76
	["falke_r9rs", 15, 1.002],  # poziom 77
	["falke_r9rs", 17, 1.002],  # poziom 78
	["falke_r9rs", 19, 1.002],  # poziom 79
	["falke_r9rs", 21, 1.006],  # poziom 80
	["falke_r9rs", 22, 1.002],  # poziom 81
	["falke_r9rs", 23, 1.003],  # poziom 82
	["falke_r9rs", 24, 1.005],  # poziom 83
	["falke_r9rs", 27, 1.005],  # poziom 84
	["falke_r9rs", 28, 1.005],  # poziom 85
	["falke_r9rs", 28, 1.015],  # poziom 86
	["falke_r9rs", 29, 1.002],  # poziom 87
	["falke_r9rs", 29, 1.005],  # poziom 88
	["falke_r9rs", 29, 1.008],  # poziom 89
	["falke_r9rs", 30, 1.001],  # poziom 90
	["falke_r9rs", 30, 1.003],  # poziom 91
	["falke_r9rs", 30, 1.011],  # poziom 92
	["falke_r9rs", 32, 1.001],  # poziom 93
	["falke_r9rs", 32, 1.002],  # poziom 94
	["falke_r9rs", 32, 1.004],  # poziom 95
	["falke_r9rs", 34, 1.001],  # poziom 96
	["falke_r9rs", 34, 1.002],  # poziom 97
	["falke_r9rs", 34, 1.004],  # poziom 98
	["falke_r9rs", 34, 1.006],  # poziom 99
	["falke_r9rs", 35, 1.002],  # poziom 100
	["falke_r9rs", 35, 1.002],  # poziom 101
]

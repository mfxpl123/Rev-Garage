class_name RivalTable
extends RefCounted
## WYGENEROWANE przez tools/balance_sim.gd (tryb --calibrate). Nie edytuj ręcznie.
##
## Każdy poziom rywala: auto, punkty ulepszeń (PartsDB.spread) i mnożnik momentu
## dobrane tak, żeby mediana czasu rywala (od zielonego, z reakcją) wypadła na TARGETS.
## Ostatni poziom tabeli to najwyższy poziom rywala w grze.

const TARGETS: Array[float] = [
	17.800,  # poziom 1
	17.450,  # poziom 2
	17.100,  # poziom 3
	16.750,  # poziom 4
	16.400,  # poziom 5
	16.050,  # poziom 6
	15.700,  # poziom 7
	15.350,  # poziom 8
	15.100,  # poziom 9
	14.850,  # poziom 10
	14.600,  # poziom 11
	14.350,  # poziom 12
	14.100,  # poziom 13
	13.850,  # poziom 14
	13.600,  # poziom 15
	13.588,  # poziom 16
	13.577,  # poziom 17
	13.565,  # poziom 18
	13.553,  # poziom 19
	13.542,  # poziom 20
	13.530,  # poziom 21
	13.518,  # poziom 22
	13.507,  # poziom 23
	13.495,  # poziom 24
	13.483,  # poziom 25
	13.472,  # poziom 26
	13.460,  # poziom 27
	13.297,  # poziom 28
	13.133,  # poziom 29
	12.970,  # poziom 30
	12.848,  # poziom 31
	12.725,  # poziom 32
	12.660,  # poziom 33
	12.595,  # poziom 34
	12.550,  # poziom 35
	12.505,  # poziom 36
	12.463,  # poziom 37
	12.420,  # poziom 38
	12.380,  # poziom 39
	12.340,  # poziom 40
	12.320,  # poziom 41
	12.300,  # poziom 42
	12.275,  # poziom 43
	12.250,  # poziom 44
	12.220,  # poziom 45
	12.190,  # poziom 46
	12.184,  # poziom 47
	12.179,  # poziom 48
	12.173,  # poziom 49
	12.167,  # poziom 50
	12.161,  # poziom 51
	12.156,  # poziom 52
	12.150,  # poziom 53
	12.144,  # poziom 54
	12.139,  # poziom 55
	12.133,  # poziom 56
	12.127,  # poziom 57
	12.121,  # poziom 58
	12.116,  # poziom 59
	12.110,  # poziom 60
	12.037,  # poziom 61
	11.965,  # poziom 62
	11.915,  # poziom 63
	11.865,  # poziom 64
	11.812,  # poziom 65
	11.760,  # poziom 66
	11.710,  # poziom 67
	11.660,  # poziom 68
	11.625,  # poziom 69
	11.590,  # poziom 70
	11.555,  # poziom 71
	11.520,  # poziom 72
	11.490,  # poziom 73
	11.460,  # poziom 74
	11.425,  # poziom 75
	11.390,  # poziom 76
	11.355,  # poziom 77
	11.320,  # poziom 78
	11.314,  # poziom 79
	11.307,  # poziom 80
	11.301,  # poziom 81
	11.294,  # poziom 82
	11.288,  # poziom 83
	11.281,  # poziom 84
	11.275,  # poziom 85
	11.269,  # poziom 86
	11.262,  # poziom 87
	11.256,  # poziom 88
	11.249,  # poziom 89
	11.243,  # poziom 90
	11.236,  # poziom 91
	11.230,  # poziom 92
	11.125,  # poziom 93
	11.020,  # poziom 94
	10.957,  # poziom 95
	10.895,  # poziom 96
	10.830,  # poziom 97
	10.765,  # poziom 98
	10.725,  # poziom 99
	10.685,  # poziom 100
	10.655,  # poziom 101
	10.625,  # poziom 102
	10.585,  # poziom 103
	10.545,  # poziom 104
	10.495,  # poziom 105
	10.445,  # poziom 106
	10.413,  # poziom 107
	10.380,  # poziom 108
	10.350,  # poziom 109
	10.320,  # poziom 110
	10.311,  # poziom 111
	10.303,  # poziom 112
	10.294,  # poziom 113
	10.286,  # poziom 114
	10.277,  # poziom 115
	10.269,  # poziom 116
	10.260,  # poziom 117
	10.251,  # poziom 118
	10.243,  # poziom 119
	10.234,  # poziom 120
	10.226,  # poziom 121
	10.217,  # poziom 122
	10.209,  # poziom 123
	10.200,  # poziom 124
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
	["hayate_kei", 30, 1.010],  # poziom 16
	["hayate_kei", 30, 1.012],  # poziom 17
	["hayate_kei", 31, 1.002],  # poziom 18
	["hayate_kei", 31, 1.004],  # poziom 19
	["hayate_kei", 31, 1.008],  # poziom 20
	["hayate_kei", 31, 1.010],  # poziom 21
	["hayate_kei", 32, 1.002],  # poziom 22
	["hayate_kei", 32, 1.005],  # poziom 23
	["hayate_kei", 32, 1.009],  # poziom 24
	["hayate_kei", 32, 1.011],  # poziom 25
	["hayate_kei", 32, 1.012],  # poziom 26
	["hayate_kei", 33, 1.001],  # poziom 27
	["hayate_r", 0, 0.889],  # poziom 28
	["hayate_r", 0, 0.928],  # poziom 29
	["hayate_r", 0, 0.967],  # poziom 30
	["hayate_r", 0, 1.002],  # poziom 31
	["hayate_r", 1, 1.013],  # poziom 32
	["hayate_r", 6, 1.004],  # poziom 33
	["hayate_r", 8, 1.005],  # poziom 34
	["hayate_r", 11, 1.008],  # poziom 35
	["hayate_r", 15, 1.004],  # poziom 36
	["hayate_r", 16, 1.003],  # poziom 37
	["hayate_r", 17, 1.001],  # poziom 38
	["hayate_r", 20, 1.015],  # poziom 39
	["hayate_r", 21, 1.012],  # poziom 40
	["hayate_r", 21, 1.012],  # poziom 41
	["hayate_r", 26, 1.001],  # poziom 42
	["hayate_r", 27, 1.003],  # poziom 43
	["hayate_r", 28, 1.003],  # poziom 44
	["hayate_r", 28, 1.003],  # poziom 45
	["hayate_r", 29, 1.004],  # poziom 46
	["hayate_r", 29, 1.005],  # poziom 47
	["hayate_r", 30, 1.001],  # poziom 48
	["hayate_r", 30, 1.002],  # poziom 49
	["hayate_r", 30, 1.003],  # poziom 50
	["hayate_r", 31, 1.001],  # poziom 51
	["hayate_r", 31, 1.002],  # poziom 52
	["hayate_r", 31, 1.003],  # poziom 53
	["hayate_r", 34, 1.001],  # poziom 54
	["hayate_r", 34, 1.001],  # poziom 55
	["hayate_r", 34, 1.001],  # poziom 56
	["hayate_r", 34, 1.001],  # poziom 57
	["hayate_r", 34, 1.001],  # poziom 58
	["hayate_r", 34, 1.001],  # poziom 59
	["hayate_r", 34, 1.001],  # poziom 60
	["kagero_rs", 0, 0.947],  # poziom 61
	["kagero_rs", 0, 0.975],  # poziom 62
	["kagero_rs", 0, 0.986],  # poziom 63
	["kagero_rs", 0, 0.998],  # poziom 64
	["kagero_rs", 0, 1.010],  # poziom 65
	["kagero_rs", 4, 1.012],  # poziom 66
	["kagero_rs", 6, 1.002],  # poziom 67
	["kagero_rs", 12, 1.002],  # poziom 68
	["kagero_rs", 13, 1.003],  # poziom 69
	["kagero_rs", 13, 1.012],  # poziom 70
	["kagero_rs", 15, 1.003],  # poziom 71
	["kagero_rs", 17, 1.001],  # poziom 72
	["kagero_rs", 20, 1.004],  # poziom 73
	["kagero_rs", 21, 1.005],  # poziom 74
	["kagero_rs", 22, 1.001],  # poziom 75
	["kagero_rs", 23, 1.016],  # poziom 76
	["kagero_rs", 27, 1.001],  # poziom 77
	["kagero_rs", 28, 1.002],  # poziom 78
	["kagero_rs", 28, 1.003],  # poziom 79
	["kagero_rs", 30, 1.002],  # poziom 80
	["kagero_rs", 30, 1.003],  # poziom 81
	["kagero_rs", 31, 1.001],  # poziom 82
	["kagero_rs", 31, 1.002],  # poziom 83
	["kagero_rs", 31, 1.003],  # poziom 84
	["kagero_rs", 32, 1.002],  # poziom 85
	["kagero_rs", 32, 1.003],  # poziom 86
	["kagero_rs", 32, 1.004],  # poziom 87
	["kagero_rs", 32, 1.005],  # poziom 88
	["kagero_rs", 32, 1.006],  # poziom 89
	["kagero_rs", 32, 1.008],  # poziom 90
	["kagero_rs", 32, 1.009],  # poziom 91
	["kagero_rs", 32, 1.010],  # poziom 92
	["raiden_gts", 0, 0.936],  # poziom 93
	["raiden_gts", 0, 0.975],  # poziom 94
	["raiden_gts", 0, 0.986],  # poziom 95
	["raiden_gts", 0, 1.002],  # poziom 96
	["raiden_gts", 4, 1.004],  # poziom 97
	["raiden_gts", 5, 1.021],  # poziom 98
	["raiden_gts", 8, 1.006],  # poziom 99
	["raiden_gts", 10, 1.003],  # poziom 100
	["raiden_gts", 14, 1.001],  # poziom 101
	["raiden_gts", 14, 1.006],  # poziom 102
	["raiden_gts", 15, 1.004],  # poziom 103
	["raiden_gts", 17, 1.003],  # poziom 104
	["raiden_gts", 21, 1.001],  # poziom 105
	["raiden_gts", 22, 1.001],  # poziom 106
	["raiden_gts", 23, 1.002],  # poziom 107
	["raiden_gts", 26, 1.001],  # poziom 108
	["raiden_gts", 28, 1.002],  # poziom 109
	["raiden_gts", 28, 1.008],  # poziom 110
	["raiden_gts", 28, 1.010],  # poziom 111
	["raiden_gts", 29, 1.001],  # poziom 112
	["raiden_gts", 29, 1.003],  # poziom 113
	["raiden_gts", 29, 1.005],  # poziom 114
	["raiden_gts", 30, 1.021],  # poziom 115
	["raiden_gts", 30, 1.023],  # poziom 116
	["raiden_gts", 30, 1.025],  # poziom 117
	["raiden_gts", 31, 1.022],  # poziom 118
	["raiden_gts", 31, 1.024],  # poziom 119
	["raiden_gts", 33, 1.002],  # poziom 120
	["raiden_gts", 33, 1.004],  # poziom 121
	["raiden_gts", 34, 1.002],  # poziom 122
	["raiden_gts", 34, 1.004],  # poziom 123
	["raiden_gts", 34, 1.005],  # poziom 124
]

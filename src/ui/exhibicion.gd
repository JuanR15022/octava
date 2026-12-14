class_name Exhibicion
extends RefCounted
## Las partidas que el tablero del menu juega solo cuando nadie toca nada: cinco clasicas que acaban en mate.
## Las jugadas de una partida no tienen dueno; los nombres son los de la historia del ajedrez.
## El rotulo de cada una esta en i18n/textos.csv (EXH_<CLAVE>).

const PARTIDAS: Array[Dictionary] = [
	{"clave": "inmortal", "san": "e4 e5 f4 exf4 Bc4 Qh4+ Kf1 b5 Bxb5 Nf6 Nf3 Qh6 d3 Nh5 Nh4 Qg5 Nf5 c6 g4 Nf6 Rg1 cxb5 h4 Qg6 h5 Qg5 "
		+ "Qf3 Ng8 Bxf4 Qf6 Nc3 Bc5 Nd5 Qxb2 Bd6 Bxg1 e5 Qxa1+ Ke2 Na6 Nxg7+ Kd8 Qf6+ Nxf6 Be7#"},
	{"clave": "opera", "san": "e4 e5 Nf3 d6 d4 Bg4 dxe5 Bxf3 Qxf3 dxe5 Bc4 Nf6 Qb3 Qe7 Nc3 c6 Bg5 b5 Nxb5 cxb5 Bxb5+ Nbd7 O-O-O Rd8 "
		+ "Rxd7 Rxd7 Rd1 Qe6 Bxd7+ Nxd7 Qb8+ Nxb8 Rd8#"},
	{"clave": "siempreviva", "san": "e4 e5 Nf3 Nc6 Bc4 Bc5 b4 Bxb4 c3 Ba5 d4 exd4 O-O d3 Qb3 Qf6 e5 Qg6 Re1 Nge7 Ba3 b5 Qxb5 Rb8 Qa4 Bb6 "
		+ "Nbd2 Bb7 Ne4 Qf5 Bxd3 Qh5 Nf6+ gxf6 exf6 Rg8 Rad1 Qxf3 Rxe7+ Nxe7 Qxd7+ Kxd7 Bf5+ Ke8 Bd7+ Kf8 Bxe7#"},
	{"clave": "peruana", "san": "e4 d5 exd5 Qxd5 Nc3 Qa5 d4 c6 Nf3 Bg4 Bf4 e6 h3 Bxf3 Qxf3 Bb4 Be2 Nd7 a3 O-O-O axb4 Qxa1+ Kd2 Qxh1 "
		+ "Qxc6+ bxc6 Ba6#"},
	{"clave": "siglo", "san": "Nf3 Nf6 c4 g6 Nc3 Bg7 d4 O-O Bf4 d5 Qb3 dxc4 Qxc4 c6 e4 Nbd7 Rd1 Nb6 Qc5 Bg4 Bg5 Na4 Qa3 Nxc3 bxc3 Nxe4 "
		+ "Bxe7 Qb6 Bc4 Nxc3 Bc5 Rfe8+ Kf1 Be6 Bxb6 Bxc4+ Kg1 Ne2+ Kf1 Nxd4+ Kg1 Ne2+ Kf1 Nc3+ Kg1 axb6 Qb4 Ra4 Qxb6 Nxd1 h3 Rxa2 "
		+ "Kh2 Nxf2 Re1 Rxe1 Qd8+ Bf8 Nxe1 Bd5 Nf3 Ne4 Qb8 b5 h4 h5 Ne5 Kg7 Kg1 Bc5+ Kf1 Ng3+ Ke1 Bb4+ Kd1 Bb3+ Kc1 Ne2+ Kb1 Nc3+ "
		+ "Kc1 Rc2#"},
]


## Las mismas partidas ya resueltas a los enteros de Posicion. El test compara cada jugada con su SAN.
## Asi empezar la exhibicion no obliga a generar todas las jugadas legales de cada posicion en un cuadro.
static var _codificadas: Array[PackedInt32Array] = [
	PackedInt32Array([
		34572, 35124, 34637, 1892, 1669, 2043, 324, 34929, 2138, 2942, 1350, 3039, 1227, 2541,
		2005, 2479, 2399, 2738, 34702, 2919, 391, 2154, 34767, 2982, 2527, 2478, 1347, 4013,
		1858, 2918, 1153, 2237, 2258, 621, 2781, 418, 2332, 9, 773, 2617, 3493, 3836,
		2901, 2942, 3371,
	]),
	PackedInt32Array([
		34572, 35124, 1350, 2803, 34507, 1978, 2331, 1374, 1347, 2347, 1669, 2942, 1109, 3387,
		1153, 2738, 2434, 34929, 2130, 2154, 2138, 3321, 131076, 3832, 3267, 3323, 199, 2868,
		3297, 3309, 3665, 3699, 3779,
	]),
	PackedInt32Array([
		34572, 35124, 1350, 2745, 1669, 2237, 34377, 1634, 1162, 2073, 34507, 1764, 98756, 1243,
		1091, 2939, 2332, 2989, 261, 3390, 1026, 34929, 2129, 3704, 1569, 2656, 705, 3194,
		1803, 2414, 1242, 2533, 2908, 2934, 2916, 4031, 192, 1383, 3332, 3370, 3288, 3324,
		2387, 3891, 3301, 3964, 3344,
	]),
	PackedInt32Array([
		34572, 35059, 2268, 2299, 1153, 2083, 34507, 2738, 1350, 1978, 1858, 2868, 1487, 1374,
		1347, 1661, 773, 3321, 1032, 134716, 1616, 32, 708, 448, 2709, 2737, 2572,
	]),
	PackedInt32Array([
		1350, 2942, 34442, 2998, 1153, 3517, 34507, 102396, 1858, 35059, 1091, 1699, 1681, 2738,
		34572, 3321, 192, 2675, 2202, 1978, 2461, 1577, 1058, 1176, 1161, 1837, 3366, 2683,
		1669, 1180, 2228, 3901, 324, 2846, 2658, 1708, 389, 786, 326, 1740, 389, 795,
		326, 1164, 389, 2672, 1616, 1592, 2649, 210, 1487, 536, 966, 835, 263, 316,
		3817, 3958, 277, 2266, 1348, 1805, 3707, 34929, 2007, 35319, 2325, 3518, 399, 2237,
		326, 1436, 261, 1634, 196, 1123, 131, 790, 66, 1164, 129, 648,
	]),
]


static func cuantas() -> int:
	return PARTIDAS.size()


static func clave(indice: int) -> String:
	return str(PARTIDAS[posmod(indice, PARTIDAS.size())]["clave"])


## Las jugadas de esa partida ya comprobadas contra las reglas.
static func jugadas(indice: int) -> PackedInt32Array:
	return _codificadas[posmod(indice, _codificadas.size())].duplicate()

class_name Stages
## Dados das 10 fases, dos inimigos e dos textos da interface.
## Os números de jogo são os mesmos de js/logic.js. O bloco `look` é novo:
## descreve a atmosfera 3D (céu, névoa, luz) de cada distrito.

const UI := {
	"title": "CITY RAID",
	"sub": "SOBRE A CIDADE",
	"start": "ESPAÇO PARA COMEÇAR",
	"best": "RECORDE",
	"phase": "FASE",
	"points": "PONTOS",
	"fuel": "COMBUSTÍVEL",
	"pause": "PAUSA",
	"clear": "FASE CONCLUÍDA",
	"over": "FIM DE JOGO",
	"win1": "CIDADE LIVRE",
	"win2": "AS 10 FASES CAÍRAM",
	"again": "ESPAÇO PARA VOLTAR",
	"low": "TANQUE BAIXO",
	"barricade": "BARRICADA À FRENTE",
	"go": "ESPAÇO PARA DECOLAR",
	"practice": "SETAS ESCOLHEM A FASE  ·  TECLAS 1 A 9 E 0 VÃO DIRETO",
	"why": {
		"fuel": "SEM COMBUSTÍVEL",
		"wall": "FORA DA AVENIDA",
		"gate": "BARRICADA INTACTA",
		"hit": "COLISÃO",
	},
}

const KINDS := {
	"heli": {"hw": 0.13, "hp": 1, "points": 150, "vz": 160.0, "speedX": 0.42},
	"car": {"hw": 0.12, "hp": 2, "points": 120, "vz": 380.0, "speedX": 0.0},
	"drone": {"hw": 0.08, "hp": 1, "points": 200, "vz": 220.0, "speedX": 1.05},
	"jet": {"hw": 0.11, "hp": 1, "points": 250, "vz": -760.0, "speedX": 0.22},
	"fuel": {"hw": 0.18, "hp": 1, "points": 0, "vz": 0.0, "speedX": 0.0, "fuel": true},
	"rubble": {"hw": 0.16, "hp": 2, "points": 40, "vz": 0.0, "speedX": 0.0},
}

# look:
#   night      noite (estrelas, lua, janelas fortes, asfalto molhado)
#   fog        densidade da névoa de distância
#   vfog       densidade da névoa volumétrica
#   wet        0..1, quanto o asfalto reflete
#   sun_az     azimute do sol em graus (0 = à frente da largada, + = direita)
#   sun_el     elevação do sol em graus
#   neon       intensidade dos letreiros e faixas de neon
#   haze       cor extra da névoa (mistura com o horizonte)
static var STAGES: Array = [
	_s({
		"id": 1, "name": "DOCKS", "sub": "PORTO ALBA",
		"tip": ["FIQUE NA AVENIDA.", "PASSE SOBRE O TANQUE PARA ABASTECER."],
		"segments": 1000, "cruise": 3200, "minSpeed": 1800, "maxSpeed": 4200, "fuelRate": 0.024,
		"curve": 0.85, "hills": 260, "width": [1.08, 1.28], "freq": 0.016,
		"gates": 1, "gateHp": 3, "skyline": 2600, "stars": false, "carHp": 2,
		"enemies": {"heli": 10, "car": 6, "drone": 0, "jet": 0, "rubble": 8, "fuel": 6},
		"pal": {"skyTop": "#1c2a4e", "skyHor": "#e88858", "sun": "#ffd2a8", "roadA": "#3c424c", "side": "#6a5848", "edge": "#e0b25a", "buildA": "#6e5348", "buildB": "#4e3c36", "win": "#ffd9a0", "win2": "#f0c080", "line": "#efe2c8"},
		"look": {"night": false, "fog": 0.0016, "vfog": 0.012, "wet": 0.7, "sun_az": 38.0, "sun_el": 6.0, "neon": 0.6, "haze": "#f4a070"},
	}),
	_s({
		"id": 2, "name": "MERCADO", "sub": "BAIRRO DO MERCADO",
		"tip": ["DESVIE DOS CARROS.", "ATIRE ANTES DA BARRICADA."],
		"segments": 1100, "cruise": 3600, "minSpeed": 2000, "maxSpeed": 4800, "fuelRate": 0.026,
		"curve": 1.35, "hills": 380, "width": [0.92, 1.18], "freq": 0.02,
		"gates": 1, "gateHp": 4, "skyline": 3400, "stars": false, "carHp": 2,
		"enemies": {"heli": 12, "car": 12, "drone": 0, "jet": 0, "rubble": 12, "fuel": 6},
		"pal": {"skyTop": "#3e86c8", "skyHor": "#f0d0a0", "sun": "#fff1c4", "roadA": "#5a5348", "side": "#8a7048", "edge": "#d07038", "buildA": "#b06838", "buildB": "#8a4c2c", "win": "#ffe6b0", "win2": "#f0c070", "line": "#f4e2c0"},
		"look": {"night": false, "fog": 0.0011, "vfog": 0.006, "wet": 0.15, "sun_az": -50.0, "sun_el": 48.0, "neon": 0.25, "haze": "#f0d8b0"},
	}),
	_s({
		"id": 3, "name": "FUNDIÇÃO", "sub": "DISTRITO INDUSTRIAL",
		"tip": ["A NÉVOA ESCONDE O PERIGO.", "ACELERE COM CALMA."],
		"segments": 1200, "cruise": 3900, "minSpeed": 2200, "maxSpeed": 5200, "fuelRate": 0.028,
		"curve": 1.25, "hills": 720, "width": [0.86, 1.14], "freq": 0.018,
		"gates": 1, "gateHp": 4, "skyline": 4600, "stars": false, "carHp": 2,
		"enemies": {"heli": 14, "car": 10, "drone": 4, "jet": 0, "rubble": 10, "fuel": 6},
		"pal": {"skyTop": "#3a342e", "skyHor": "#c47848", "sun": "#ffb060", "roadA": "#3a3834", "side": "#5a5048", "edge": "#c86830", "buildA": "#5c4038", "buildB": "#3e302c", "win": "#ff7a32", "win2": "#ffb060", "line": "#e0a070"},
		"look": {"night": false, "fog": 0.0042, "vfog": 0.035, "wet": 0.35, "sun_az": 22.0, "sun_el": 9.0, "neon": 0.7, "haze": "#c87848"},
	}),
	_s({
		"id": 4, "name": "CIDADE VELHA", "sub": "TELHADOS E BECOS",
		"tip": ["RUAS ESTREITAS.", "O LIXO BLOQUEIA UM LADO."],
		"segments": 1200, "cruise": 4000, "minSpeed": 2200, "maxSpeed": 5400, "fuelRate": 0.03,
		"curve": 2.35, "hills": 480, "width": [0.74, 1.05], "freq": 0.028,
		"gates": 1, "gateHp": 5, "skyline": 3800, "stars": false, "carHp": 2,
		"enemies": {"heli": 10, "car": 8, "drone": 10, "jet": 0, "rubble": 16, "fuel": 6},
		"pal": {"skyTop": "#241430", "skyHor": "#c45a78", "sun": "#ffb0c0", "roadA": "#3a3038", "side": "#6a4850", "edge": "#e07858", "buildA": "#7a4050", "buildB": "#542838", "win": "#ffc0a8", "win2": "#f09070", "line": "#f0d0c0"},
		"look": {"night": false, "fog": 0.0022, "vfog": 0.016, "wet": 0.6, "sun_az": 62.0, "sun_el": 3.0, "neon": 0.8, "haze": "#d06880"},
	}),
	_s({
		"id": 5, "name": "NEON", "sub": "CORTE DA METRÔ",
		"tip": ["DOIS BLOQUEIOS.", "DRONES CRUZAM A PISTA."],
		"segments": 1300, "cruise": 4400, "minSpeed": 2400, "maxSpeed": 6000, "fuelRate": 0.032,
		"curve": 1.9, "hills": 300, "width": [0.76, 1.1], "freq": 0.022,
		"gates": 2, "gateHp": 4, "skyline": 5200, "stars": true, "carHp": 2,
		"enemies": {"heli": 12, "car": 6, "drone": 14, "jet": 4, "rubble": 12, "fuel": 7},
		"pal": {"skyTop": "#080c1c", "skyHor": "#1a2868", "sun": "#88c0ff", "roadA": "#1a1c28", "side": "#242838", "edge": "#ff3d8a", "buildA": "#1e2848", "buildB": "#14182c", "win": "#ff3d8a", "win2": "#3de0ff", "line": "#f0f4ff"},
		"look": {"night": true, "fog": 0.0024, "vfog": 0.022, "wet": 1.0, "sun_az": 0.0, "sun_el": 28.0, "neon": 1.6, "haze": "#3a2a80"},
	}),
	_s({
		"id": 6, "name": "TORRES", "sub": "EIXO FINANCEIRO",
		"tip": ["JATOS VÊM DE FRENTE.", "NÃO PARE NO MEIO DA AVENIDA."],
		"segments": 1300, "cruise": 4800, "minSpeed": 2600, "maxSpeed": 6600, "fuelRate": 0.034,
		"curve": 1.55, "hills": 640, "width": [0.82, 1.16], "freq": 0.016,
		"gates": 2, "gateHp": 5, "skyline": 9200, "stars": false, "carHp": 2,
		"enemies": {"heli": 8, "car": 14, "drone": 8, "jet": 8, "rubble": 10, "fuel": 6},
		"pal": {"skyTop": "#1a2848", "skyHor": "#f0a060", "sun": "#ffe0b0", "roadA": "#4a4e56", "side": "#7a8088", "edge": "#f0c060", "buildA": "#8a929c", "buildB": "#686e78", "win": "#ffe8c8", "win2": "#fff6e8", "line": "#fff4d8"},
		"look": {"night": false, "fog": 0.0015, "vfog": 0.01, "wet": 0.45, "sun_az": -55.0, "sun_el": 11.0, "neon": 0.5, "haze": "#f0a868"},
	}),
	_s({
		"id": 7, "name": "EXPRESSA", "sub": "VIA ELEVADA",
		"tip": ["VELOCIDADE ALTA QUEIMA O TANQUE.", "ABASTEÇA CEDO."],
		"segments": 1400, "cruise": 5600, "minSpeed": 3200, "maxSpeed": 7600, "fuelRate": 0.04,
		"curve": 1.7, "hills": 220, "width": [0.88, 1.2], "freq": 0.014,
		"gates": 2, "gateHp": 5, "skyline": 3000, "stars": false, "carHp": 2,
		"enemies": {"heli": 6, "car": 18, "drone": 6, "jet": 10, "rubble": 8, "fuel": 7},
		"pal": {"skyTop": "#2a68b8", "skyHor": "#c0dcf4", "sun": "#fff6e0", "roadA": "#5a5e62", "side": "#8a9094", "edge": "#f0d060", "buildA": "#9aa2a8", "buildB": "#7a8288", "win": "#d8e8f4", "win2": "#ffffff", "line": "#ffffff"},
		"look": {"night": false, "fog": 0.0009, "vfog": 0.004, "wet": 0.1, "sun_az": 10.0, "sun_el": 62.0, "neon": 0.2, "haze": "#c8e0f8"},
	}),
	_s({
		"id": 8, "name": "VIELAS", "sub": "BAIRRO BAIXO",
		"tip": ["CURVAS FECHADAS EMPURRAM O JATO.", "CORRIJA O TEMPO TODO."],
		"segments": 1300, "cruise": 4600, "minSpeed": 2600, "maxSpeed": 6200, "fuelRate": 0.036,
		"curve": 3.05, "hills": 520, "width": [0.64, 0.96], "freq": 0.032,
		"gates": 2, "gateHp": 6, "skyline": 3600, "stars": true, "carHp": 2,
		"enemies": {"heli": 14, "car": 8, "drone": 16, "jet": 6, "rubble": 18, "fuel": 7},
		"pal": {"skyTop": "#07140c", "skyHor": "#143028", "sun": "#b0ff70", "roadA": "#1a221c", "side": "#2a382c", "edge": "#c6ff4a", "buildA": "#243028", "buildB": "#182018", "win": "#c6ff4a", "win2": "#e8ffb0", "line": "#e8ffc0"},
		"look": {"night": true, "fog": 0.0034, "vfog": 0.03, "wet": 1.0, "sun_az": 40.0, "sun_el": 22.0, "neon": 1.4, "haze": "#2a5a30"},
	}),
	_s({
		"id": 9, "name": "CÍVICO", "sub": "CENTRO ADMINISTRATIVO",
		"tip": ["BLINDADOS LEVAM MAIS TIROS.", "TEM TRÊS BARRICADAS."],
		"segments": 1500, "cruise": 5200, "minSpeed": 3000, "maxSpeed": 7200, "fuelRate": 0.04,
		"curve": 2.15, "hills": 420, "width": [0.72, 1.06], "freq": 0.02,
		"gates": 3, "gateHp": 6, "skyline": 7400, "stars": false, "carHp": 3,
		"enemies": {"heli": 12, "car": 16, "drone": 12, "jet": 12, "rubble": 14, "fuel": 7},
		"pal": {"skyTop": "#6888b0", "skyHor": "#f2efe6", "sun": "#fff8ee", "roadA": "#6a6864", "side": "#b0aaa0", "edge": "#c43030", "buildA": "#d8d2c8", "buildB": "#b8b0a4", "win": "#f8f4ea", "win2": "#ffe0c0", "line": "#fffaf2"},
		"look": {"night": false, "fog": 0.0013, "vfog": 0.008, "wet": 0.25, "sun_az": 45.0, "sun_el": 34.0, "neon": 0.3, "haze": "#f4f0e8"},
	}),
	_s({
		"id": 10, "name": "CIDADELA", "sub": "NÚCLEO DA CIDADE",
		"tip": ["A CIDADELA NÃO PERDOA.", "DESTRUA OS BLOQUEIOS E SIGA."],
		"segments": 1600, "cruise": 6000, "minSpeed": 3400, "maxSpeed": 8200, "fuelRate": 0.044,
		"curve": 2.7, "hills": 860, "width": [0.66, 1.02], "freq": 0.024,
		"gates": 3, "gateHp": 8, "skyline": 8600, "stars": true, "carHp": 3,
		"enemies": {"heli": 16, "car": 14, "drone": 18, "jet": 16, "rubble": 16, "fuel": 8},
		"pal": {"skyTop": "#10080c", "skyHor": "#401018", "sun": "#ff4020", "roadA": "#221418", "side": "#3a2024", "edge": "#ffb040", "buildA": "#30181c", "buildB": "#1c1014", "win": "#ff5a30", "win2": "#ffd0a0", "line": "#ffd8b0"},
		"look": {"night": true, "fog": 0.003, "vfog": 0.028, "wet": 0.9, "sun_az": -8.0, "sun_el": 12.0, "neon": 1.5, "haze": "#802018"},
	}),
]


static func _s(p: Dictionary) -> Dictionary:
	p["thrust"] = (p["maxSpeed"] - p["minSpeed"]) / 1.5
	p["brake"] = (p["maxSpeed"] - p["minSpeed"]) / 1.05
	p["seed"] = 4000 + int(p["id"]) * 97
	return p


static func col(stage: Dictionary, key: String) -> Color:
	return Color.html(stage["pal"][key])

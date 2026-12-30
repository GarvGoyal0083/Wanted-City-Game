extends RefCounted










const KINDS := {
	"highway": { "w": 16.0, "sw": 0.0, "lanes": [2.0, 5.6], "speed": 24.0, "rank": 4 },
	"avenue": { "w": 15.0, "sw": 4.0, "lanes": [1.7, 4.7], "speed": 14.0, "rank": 3 },
	"road": { "w": 11.0, "sw": 3.5, "lanes": [2.4], "speed": 13.0, "rank": 2 },
	"street": { "w": 9.0, "sw": 2.8, "lanes": [2.2], "speed": 10.0, "rank": 1 },
	"alley": { "w": 5.5, "sw": 0.0, "lanes": [0.0], "speed": 5.0, "rank": 0 },
}

const ROADS := [

	{ "name": "Ring Highway", "kind": "highway", "r": 32.0, "pts": [
		Vector2(-200, 135), Vector2(-226, 118), Vector2(-232, 90), Vector2(-232, -200),
		Vector2(-226, -226), Vector2(-200, -232), Vector2(200, -232), Vector2(226, -226),
		Vector2(232, -200), Vector2(232, 95), Vector2(226, 122), Vector2(200, 138)] },
	{ "name": "Ocean Drive", "kind": "road", "r": 40.0, "pts": [
		Vector2(-200, 135), Vector2(-150, 142), Vector2(-100, 140), Vector2(-40, 145),
		Vector2(18, 141), Vector2(45, 146), Vector2(76, 142), Vector2(102, 138)] },


	{ "name": "Harbor Ave", "kind": "avenue", "pts": [Vector2(-100, -105), Vector2(-100, 142)] },
	{ "name": "Central Ave", "kind": "avenue", "r": 30.0, "pts": [
		Vector2(-40, -232), Vector2(-46, -200), Vector2(-36, -165), Vector2(-40, -130), Vector2(-40, 145)] },
	{ "name": "Bayview Ave", "kind": "avenue", "pts": [Vector2(18, -165), Vector2(18, 141)] },
	{ "name": "First St", "kind": "avenue", "pts": [Vector2(-100, -105), Vector2(18, -105)] },
	{ "name": "Market St", "kind": "avenue", "pts": [Vector2(-100, -50), Vector2(18, -50)] },
	{ "name": "Verano Blvd", "kind": "avenue", "r": 25.0, "pts": [
		Vector2(-232, -30), Vector2(-222, -8), Vector2(-200, 4), Vector2(-160, 0), Vector2(-125, 8),
		Vector2(-100, 5), Vector2(18, 5), Vector2(35, 5), Vector2(62, -1), Vector2(88, -8), Vector2(102, -10)] },
	{ "name": "Palm St", "kind": "avenue", "pts": [Vector2(-100, 60), Vector2(18, 60)] },
	{ "name": "Shore St", "kind": "avenue", "pts": [Vector2(-100, 110), Vector2(18, 110)] },
	{ "name": "Grand Ave", "kind": "avenue", "pts": [Vector2(-100, 110), Vector2(18, -105)] },
	{ "name": "Bank Alley", "kind": "alley", "pts": [Vector2(-100, -27), Vector2(-40, -27)] },
	{ "name": "Clinic Alley", "kind": "alley", "pts": [Vector2(-40, -78), Vector2(1, -78)] },


	{ "name": "Calle Vieja", "kind": "street", "pts": [Vector2(102, -205), Vector2(102, 70)] },
	{ "name": "Calle Torcida", "kind": "street", "r": 15.0, "pts": [
		Vector2(140, -205), Vector2(135, -150), Vector2(145, -100), Vector2(138, -55),
		Vector2(142, -10), Vector2(140, 30), Vector2(140, 70)] },
	{ "name": "Calle Mercado", "kind": "street", "pts": [Vector2(178, -150), Vector2(178, 70)] },
	{ "name": "Calle Alta", "kind": "street", "pts": [Vector2(212, -205), Vector2(212, 70)] },
	{ "name": "Calle Norte", "kind": "street", "pts": [Vector2(102, -205), Vector2(212, -205)] },
	{ "name": "Calle Luna", "kind": "street", "pts": [Vector2(102, -150), Vector2(212, -150)] },
	{ "name": "Calle Sol", "kind": "street", "pts": [Vector2(102, -95), Vector2(212, -108)] },
	{ "name": "Calle Faro", "kind": "street", "pts": [Vector2(102, -55), Vector2(212, -55)] },
	{ "name": "East Ramp", "kind": "road", "r": 15.0, "pts": [Vector2(212, -55), Vector2(225, -62), Vector2(232, -80)] },
	{ "name": "Verano Blvd", "kind": "road", "pts": [Vector2(102, -10), Vector2(212, -10)] },
	{ "name": "Calle Rosa", "kind": "street", "pts": [Vector2(102, 30), Vector2(178, 30)] },
	{ "name": "Dock St", "kind": "road", "pts": [Vector2(102, 70), Vector2(212, 70)] },
	{ "name": "Cat Alley", "kind": "alley", "pts": [Vector2(102, -125), Vector2(140, -125)] },
	{ "name": "Laundry Alley", "kind": "alley", "pts": [Vector2(178, -80), Vector2(212, -80)] },
	{ "name": "Mango Alley", "kind": "alley", "pts": [Vector2(140, 8), Vector2(178, 8)] },
	{ "name": "Bell Alley", "kind": "alley", "pts": [Vector2(178, -128), Vector2(212, -128)] },


	{ "name": "Cargo Rd", "kind": "road", "pts": [Vector2(102, 70), Vector2(102, 138)] },
	{ "name": "Crane Rd", "kind": "road", "pts": [Vector2(178, 70), Vector2(178, 138)] },
	{ "name": "Quay Rd", "kind": "road", "pts": [Vector2(102, 138), Vector2(200, 138)] },


	{ "name": "Maple Loop", "kind": "street", "r": 30.0, "pts": [
		Vector2(-100, -50), Vector2(-125, -58), Vector2(-155, -45), Vector2(-188, -62), Vector2(-206, -95),
		Vector2(-196, -132), Vector2(-162, -142), Vector2(-128, -126), Vector2(-100, -105)] },
	{ "name": "Ridge Rd", "kind": "street", "r": 20.0, "pts": [
		Vector2(-160, -141), Vector2(-150, -165), Vector2(-163, -186), Vector2(-172, -190)] },
	{ "name": "Summit Rd", "kind": "street", "r": 30.0, "pts": [
		Vector2(-128, -126), Vector2(-100, -160), Vector2(-40, -170), Vector2(18, -165)] },
	{ "name": "Cedar St", "kind": "street", "r": 20.0, "pts": [Vector2(-155, -45), Vector2(-158, -20), Vector2(-160, 0)] },
	{ "name": "Birch Ln", "kind": "street", "r": 20.0, "pts": [Vector2(-125, 7), Vector2(-118, 35), Vector2(-120, 64)] },
	{ "name": "Airfield Rd", "kind": "road", "pts": [Vector2(-232, -30), Vector2(-258, -30)] },
	{ "name": "Orchard Way", "kind": "street", "r": 30.0, "pts": [
		Vector2(-100, 60), Vector2(-125, 65), Vector2(-155, 55), Vector2(-188, 72), Vector2(-198, 100), Vector2(-182, 140)] },
]


const SPECIALS := [
	["bank", Vector2(-70, -7), 18.0, 12.0, 16.0],
	["station", Vector2(-70, -60), 18.0, 12.0, 12.0],
	["hospital", Vector2(-70, -95), 22.0, 14.0, 24.0],
	["garage", Vector2(120, 42), 14.0, 12.0, 7.0],
	["spray", Vector2(158, -66), 12.0, 12.0, 6.0],
	["guns", Vector2(195, -22), 12.0, 12.0, 8.0],
	["safehouse", Vector2(-150, 20), 12.0, 10.0, 4.0],
]

const PLAZA := Rect2(-40, 60, 58, 50)
const DOCKS_POINT := Vector2(150, 156)
const QUAY_Z := 168.0
const LOOKOUT := Vector2(-174, -194)
const PIER_X := -60.0
const CONSTRUCTION := [Vector2(-40, -45), Vector2(-40, -2)]
const RACE_POINTS := [Vector2(-40, 60), Vector2(18, 5), Vector2(102, -10), Vector2(178, -10),
	Vector2(178, 70), Vector2(178, 138), Vector2(102, 138), Vector2(18, 141), Vector2(-100, 140), Vector2(-100, 60)]
const PARKING := [Vector2(-32, 70), Vector2(-62, 12), Vector2(-20, -44), Vector2(110, 64), Vector2(190, -16),
	Vector2(-140, 10), Vector2(-60, 116), Vector2(150, 76), Vector2(-10, 147), Vector2(130, 132)]


const AIRFIELD := Rect2(-770, -140, 518, 190)

const DISTRICT_NAMES := ["Downtown", "Old Town", "Docks", "Beach", "Suburbs", "Riverside"]
const DISTRICT_CENTERS := [Vector2(-40, 10), Vector2(158, -80), Vector2(150, 110), Vector2(-90, 160),
	Vector2(-165, -60), Vector2(62, -120)]


static func river_x(z: float) -> float:
	return 62.0 + 14.0 * sin(z / 70.0)


static func coast_z(x: float) -> float:
	if x > 88.0:
		return QUAY_Z
	return 178.0 + 7.0 * sin(x / 45.0) + 4.0 * sin(x / 17.0)



static func district_at(x: float, z: float) -> int:
	if absf(x - river_x(z)) < 22.0 and z < 125.0:
		return 5
	if x > 88.0:
		return 2 if z > 66.0 else 1
	if z > 118.0:
		return 3
	if x > -108.0 and z > -112.0:
		return 0
	return 4

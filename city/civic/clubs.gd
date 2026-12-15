extends RefCounted

const NAMES := ["FK Željezničar", "FK Sarajevo"]
const MAP_LABELS := ["Željo", "Sarajevo"]
const COLORS := [Color("#416a99"), Color("#a64755")]
const AREAS := [
	[
		[Vector2(-3745,970), Vector2(-3340,940), Vector2(-3190,1025), Vector2(-3110,1180), Vector2(-3260,1390), Vector2(-3700,1370)],
		[Vector2(-3150,840), Vector2(-3020,850), Vector2(-2995,955), Vector2(-3140,965)],
		[Vector2(-2570,675), Vector2(-2425,700), Vector2(-2436,798), Vector2(-2565,800)],
	],
	[
		[Vector2(-1885,-1980), Vector2(-1450,-2020), Vector2(-1340,-1810),
		 Vector2(-1440,-1565), Vector2(-1805,-1595)],
		[Vector2(-1565,-1170), Vector2(-1375,-1150), Vector2(-1310,-1050),
		 Vector2(-1430,-1018), Vector2(-1550,-1040)],
	],
]


static func district_at(point: Vector2) -> String:
	for club in AREAS.size():
		for polygon: Array in AREAS[club]:
			if Geometry2D.is_point_in_polygon(point, PackedVector2Array(polygon)):
				return "Željo · FK Željezničar · Grbavica" if club == 0 else "FK Sarajevo · Koševo and Ciglane"
	return ""

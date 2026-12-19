extends SceneTree

const Town := preload("res://game/town.gd")
const Room := preload("res://game/room.gd")
const C := preload("res://game/catalog.gd")
var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures+=1
		printerr(label)

func walk(map, a: Vector2, b: Vector2, label: String) -> void:
	check(map.free_at(b),label+" blocked "+str(b))
	var route: PackedVector2Array = map.path(a,b)
	check(not route.is_empty(),label+" unreachable")
	var pos := a
	for point in route:
		var next: Vector2 = map.slide(pos,point-pos)
		if not next.is_equal_approx(point):
			check(false,label+" hit at "+str(next)+" going to "+str(point))
			return
		pos=next
	check(pos.distance_to(b)<45,label+" did not arrive")

func _initialize() -> void:
	var town := Town.new()
	var start := C.zone(1)
	for z in C.ZONES.size():
		walk(town,start,C.zone(z),C.ZONES[z][0])
	for id in C.HOUSES.size():
		var name: String = C.HOUSES[id][0]
		walk(town,start,C.door(id),name)
		walk(town,C.door(id),town.back_doors[id],name+" side")
		var room := Room.new(id)
		walk(room,room.front,room.side,name+" inside")
		walk(room,room.front,room.loot,name+" loot")
	for b in C.BRIDGES:
		var a := C.world(b[0]-b[2]*0.5,b[1])
		var z := C.world(b[0]+b[2]*0.5,b[1])
		walk(town,a,z,"bridge "+str(b))
		check(not town.free_at(C.world(b[0],b[1]+b[3])),"river under "+str(b))
	for id in C.STATIONS+[9]:
		walk(town,C.zone(id),town.devices[id],str(id)+" switch")
	for v in C.RUINS:
		walk(town,C.zone(6),C.zone(6)+v,"ruins")
	print("Routes: ",count," checks, ",failures," failures")
	quit(1 if failures else 0)

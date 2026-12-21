extends RefCounted

const C := preload("res://game/catalog.gd")
const Town := preload("res://game/town.gd")
# 三个电站可以任意排序。路口按上一站和下一站衔接，去、回各占一座桥。
var options := []
var order := []
var paths := {}

func _init(rng: RandomNumberGenerator) -> void:
	for count in [4,3,3,2,3,3]:
		options.append(rng.randi_range(0,count-1))

func _via(previous: int, target: int, stations: Array) -> Array:
	var mill: Array=[[441,348],[482,285],[528,278]][options[1]]
	var clock: Array=[[410,88],[456,127],[501,128]][options[2]]
	var park: Array=[[1243,607],[1376,603],[1433,581]][options[4]]
	match target:
		0:
			var entrance: Array=[[314,719],[460,724],[478,598],[554,713]][options[0]]
			return [entrance,[660,580],[690,515]]
		4:
			if previous==5:
				return [clock,[268,72],[189,75]]
			if previous==7:
				if stations[0]==5:
					return [[1272,489],[1084,393],[730,343],[456,244],[292,86],[215,76]]
				return [[1345,314],[1252,236],[1112,264],[731,241],mill,[165,215]]
			return [mill,[236,259],[165,205]]
		5:
			if previous==4:
				return [[298,93],clock]
			if previous==7:
				return [[1345,314],[1252,236],[1112,264],[901,186]]
			return [[[759,336],[813,309],[858,285]][options[2]],[768,200]]
		7:
			if previous==0:
				return [[894,420],[1084,393],[1235,478]]
			if previous==4:
				return [[282,286],[612,292],[1084,393],[1235,478]] if stations[-1]!=7 else [[282,286],[612,292],[1084,393]]
			if stations[-1]!=7 or options[3]==0:
				return [[1112,264],[1251,304]]
			return [[1084,393]]
		9:
			if previous==4:
				return [[190,318],[420,476],[783,528],[1110,521],park]
			if previous==5:
				return [[688,311],[863,477],[1110,521],park]
			return [park]
		11:
			return [[1327,832],[1256,807],[1050,681],[[810,839],[894,872],[904,787]][options[5]]]
	return []

func arrange(town: Town, stations: Array) -> void:
	if order==stations:
		return
	order=stations.duplicate()
	var previous := -1
	var start := C.orchard_start()
	for target in [0]+order+[9,11]:
		var goal: Vector2=town.devices.get(target,C.zone(target))
		var route := PackedVector2Array()
		for xy in _via(previous,target,order):
			var via := town.safe(C.world(xy[0],xy[1]))
			route.append_array(town.path(start,via))
			start=via
		route.append_array(town.path(start,goal))
		paths[target]=route
		start=goal
		previous=target

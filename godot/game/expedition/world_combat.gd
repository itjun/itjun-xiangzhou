extends RefCounted

const Tale := preload("res://game/expedition/tale.gd")
const C := Tale.C
const Plan := Tale.Plan

# 路口用底图坐标，编号在各章和读档之间保持一致。
const TOWERS := [[0,139,812],[0,307,493],[1,260,153],[1,631,466],[2,991,543],[2,1387,424],[3,1354,858]]
const ELITES := [[1,717,437],[1,812,188],[2,1288,348],[2,1388,162]]
const PACKS := [
	[[67,754],[195,744],[274,652],[275,570],[189,501],[311,439]],
	[[131,350],[224,224],[385,146],[596,181],[756,242],[544,455]],
	[[946,203],[923,491],[1217,461],[1410,370],[1324,181],[1194,142]],
	[[1289,685],[1397,686],[1444,774],[1256,830],[1428,893]],
	[[477,668],[525,778],[607,696],[656,832],[787,870],[825,720]]
]

static func sites(town, chapter: int, number: int) -> Array:
	var result := []
	var rng := RandomNumberGenerator.new()
	rng.seed=number
	for kind in ["tower","elite","pack"]:
		var rows := []
		if kind=="pack":
			for i in chapter+1:
				for xy in PACKS[i]:
					rows.append([i,xy[0],xy[1]])
		else:
			rows=TOWERS if kind=="tower" else ELITES
		for i in rows.size():
			var row: Array=rows[i]
			if row[0]>chapter:
				continue
			var p := C.world(row[1],row[2])
			if kind=="pack":
				p+=Vector2(rng.randi_range(-70,70),rng.randi_range(-45,45))
			var at: Vector2=town.ground(p)
			var zone := C.nearest_zone(at)
			if kind=="elite":
				zone=[0,5,7,6][i]
			result.append({"id":kind+str(i),"kind":kind,"at":at,"zone":zone,"chapter":row[0]})
	return result

static func encounter(town, site: Dictionary, number: int, family: bool) -> Plan:
	var kind: String=site.kind
	var level := Plan.new(site.chapter,1,number,-1,"road" if kind=="pack" else kind)
	level.locate(town,{"zone":site.zone,"room":-1,"at":site.at,"action":"challenge",
		"task":{"pack":"赶走泥团怪","tower":"守住哨塔","elite":"挑战精英"}[kind]},family)
	level.tag+=site.id
	level.is_station=false
	level.is_boss=false
	level.is_elite=kind=="elite"
	if level.is_elite:
		level.elite={0:0,5:2,7:1,6:2}[site.zone]
	if kind=="pack":
		level.wave_count=1
		if family:
			_family_patrol(level)
	return level

# 只用据点自己的随机序列，读档和脱战重来保持同一组敌人。
static func _family_patrol(level: Plan) -> void:
	var chapter := level.story
	level.hp_scale=[0.80,1.08,1.38,1.66,1.92][chapter]
	var rng := level.rng("patrol")
	var roll := rng.randi_range(0,9)
	level.formation="cluster" if roll<5 else ("split" if roll<8 else "support")
	var kinds := ["walker","walker","runner"]
	if chapter==0:
		if rng.randi_range(0,3)!=0:
			kinds.append("walker")
	else:
		kinds.append("orange")
		if chapter>=3 or rng.randi_range(0,3)!=0:
			kinds.append("walker" if chapter==1 else "runner")
		if chapter>=3 and rng.randi_range(0,3)!=0:
			kinds.append("walker" if chapter==3 else "runner")
	level.patrol=Plan.shuffled(kinds,rng)

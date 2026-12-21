class_name Itinerary
extends RefCounted

const Plan := preload("res://game/expedition/plan.gd")
const Town := preload("res://game/town.gd")
const C := Plan.C
const Stories := Plan.Stories
# 坐标沿用全镇地图。室内任务指向真实的门，过河按本局的桥口连接两岸。
const STOPS := [
	[[1,107,850],[1,139,755],[1,176,691,1],[1,228,588],[2,246,479]],
	[[2,246,511],[3,161,325],[4,350,164],[5,652,106,6],[5,762,136]],
	[[7,1460,443,12],[7,1296,422],[8,0,0],[8,0,0],[8,1014,521],[8,1065,521]],
	[[3,161,326],[4,194,135],[7,1296,419],[9,1353,689],[9,1331,766],[9,1360,767]],
	[[0,685,487],[],[],[],[9,1359,769],[10,585,728],[11,690,895,17],[11,712,894]]
]
const WELCOME := [
	"果农爷爷的筐翻啦！先去树下捡苹果。",
	"苹果车底下有个小齿轮。快给钟楼送去！",
	"钟声响了，河对岸还有人。先到仓库取木板。",
	"电工把保险丝落在城门了。带它去修摩天轮。",
	"末班车还没电。戴铁锅的家伙抢了钥匙！"
]
const ARRIVAL := [
	["别让它们踩坏地上的苹果！","树篱后面还藏着一筐！","借个把手，推车才省力。","果车要过弯了，帮它开路！","贪吃怪追上来了！把它引向空筐。"],
	["从花坛旁捡回齿轮。","追兵把钟摆藏在门后了。","在风车下找到发条。","请师傅把零件装上。","躲开前两拍，第三拍站到金钟旁！"],
	["先把木板捆紧。","水车边有人在招手！","护住东岸，大家准备过桥！","赶走追兵，把断掉的桥栏扶起来。","再守一会儿，最后一家快到了。","等队长冲过头，趁它转身再打！"],
	["把保险丝带去风车田。","推一把草捆，挡住追兵！","开水闸，水轮就能动。","护住座舱，接好彩灯！","把总闸推上去！","找脚下的灯倒着转的那一个。"],
	["躲开冲撞，锅帽就会掉下来。","来，把电送出去！","还有两站，加把劲！","最后一站！","把乐园的电送到车站！","穿过街口，大厅就在前面。","请站长给车票盖章。","先躲开大脚印，再往旁边闪！"]
]
const DONE := [
	["第一筐捡好啦！沿着树行去找第二筐。","两筐都齐了，去酿果坊借车。","把手装好啦！果车会跟着你。","庄园就在前面。小心，谁在闻苹果？","苹果送到啦！"],
	["找到齿轮了！去西门找钟摆。","钟摆在这儿，去风车田找发条。","零件齐了，交给钟表铺的师傅。","大钟能走了，可钟声怎么多了一拍？","听，钟声回来了！"],
	["带着木板去水车边接人。","乡亲准备好了，带大家过河。","跟紧我，过桥到西岸修桥栏。","乡亲们到西岸啦！去木桥巷断后。","队长追来了！","大家都安全了。"],
	["拿到保险丝，去风车田。","风车转起来了。去工坊放水！","水轮转啦！到乐园修座舱。","座舱挂稳了，快去合闸。","灯亮了，里面有个影子在倒着转！","摩天轮转起来啦！"],
	["钥匙拿到了。三座电站先去哪儿都行。","第一站通电了！","第二站也亮了。","三座都亮了，去乐园送电。","站台亮了，回红瓦街。","车站就在前面。去候车大厅核票。","车票收好。谁在站台上跺脚？","赶上车了！"]
]

static func _anchor(town: Town, p: Vector2, random: RandomNumberGenerator, spread: int) -> Vector2:
	for i in 16:
		var point := town.safe(p+Vector2(random.randf_range(-spread,spread),random.randf_range(-spread,spread)*0.57))
		if town.visible_ground(point) and town.free_at(point,Vector2(52,34)) and not town.near_steps(point):
			return point
	return town.ground(p)

static func sites(town: Town, story: int, stage: int, seed_value: int, lights: Array, flags: Dictionary, extras: int, leg := {}) -> Array:
	var choices := []
	var stations := [-1]
	if story==Stories.TRAIN and stage in [2,3,4]:
		stations=C.STATIONS.filter(func(id):return id not in lights)
	for station: int in stations:
		var plan := Plan.new(story,stage,seed_value,station)
		var row: Array=leg.get("row",STOPS[story][stage-1])
		var zone: int=station if station>=0 else row[0]
		var room: int=row[3] if row.size()>3 else -1
		var bridge: int=leg.get("bridge",-1)
		var at: Vector2
		var random := plan.rng("streets")
		if station>=0:
			at=Itinerary._anchor(town,C.zone(station)+Vector2(0,70),random,67)
		elif room>=0:
			at=C.door(room)
		elif leg.get("fixed",false):
			at=town.ground(C.world(row[1],row[2]))
		elif leg.is_empty() and story==Stories.BRIDGE and stage in [3,4]:
			bridge=plan.bridge
			var b: Array=C.BRIDGES[bridge]
			var side := 1 if stage==3 else -1
			at=Itinerary._anchor(town,C.world(b[0]+side*(b[2]*0.5+6),b[1]),random,60)
		else:
			var place := C.world(row[1],row[2])
			if story==Stories.APPLES and stage==4:
				place=C.world(213,574) if flags.get("lane",0)==0 else C.world(268,598)
			at=Itinerary._anchor(town,place,random,76 if plan.is_boss else 156)
		var title: String=C.HOUSES[room][0] if room>=0 else C.ZONES[zone][0]
		if bridge>=0:
			var is_east: bool=at.x>C.BRIDGES[bridge][0]*C.SCALE.x
			title=Plan.BRIDGES[bridge]+("东岸" if is_east else "西岸")
		if station>=0:
			title=C.ZONES[station][0]+"电站"
		var road := {"at":at,"zone":zone,"room":room,"station":station,"route":"road","name":title,"bridge":bridge}
		choices.append(road)
		if extras>=2 or room>=0 or stage not in Plan.RISKS[story] or leg.get("is_safe",false):
			continue
		# 支线就是一条临街岔路。到达其中一处才会确定这一段的路线。
		var route := "tower" if plan.rng("risk").randi()%2==0 else "elite"
		var side_path := road.duplicate()
		for sign_x in [1,-1]:
			var fork := Itinerary._anchor(town,at+Vector2(680*sign_x,122),random,104)
			if fork.distance_to(at)<507 or fork.distance_to(at)>945 or absf(fork.x/C.SCALE.x-C.river_x(fork.y/C.SCALE.y))<45:
				continue
			var way := town.path(at,fork)
			if way.is_empty() or way.size()>45:
				continue
			side_path.at=fork
			side_path.route=route
			side_path.name=title+" · "+(Plan.TOWER_NAMES[plan.tower] if route=="tower" else "精英")
			choices.append(side_path)
			break
	return choices

static func start(town: Town, site: Dictionary, story: int) -> Vector2:
	var at: Vector2=site.at
	if story==Stories.APPLES:
		return C.orchard_start()
	for dir in [Vector2(-326,206),Vector2(335,166),Vector2(-401,15),Vector2(355,-154)]:
		var p := town.safe(at+dir)
		if town.free_at(p) and p.distance_to(at)>310 and town.path(p,at).size() in range(1,28):
			return p
	return town.safe(at+Vector2(0,341))

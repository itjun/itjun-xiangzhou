extends RefCounted

const C := preload("res://game/catalog.gd")
const Town := preload("res://game/town.gd")
const TrainRoutes := preload("res://game/train_routes.gd")
const Growth := preload("res://game/growth.gd")
enum {APPLES, CLOCK, BRIDGE, PARK, TRAIN}
const TITLES := ["找回丢失的小苹果","唤醒沉睡的钟楼","守住右江大桥","点亮星灯乐园","最后一班电车"]
const GOALS := ["捡起苹果，护送果车到庄园","找回零件，敲响高台上的钟","接应乡亲，守住木桥巷","接通电源，修好摩天轮","点亮三座电站，打败大脚怪"]
const ENDINGS := ["苹果送到啦！","钟声响起来了！","大家都过桥啦！","摩天轮转起来了！","赶上末班车了！"]
const FINALES := ["果农把最甜的苹果分给了大家","钟声传遍山谷，小镇醒来了","乡亲们平安回家了","小朋友们坐上了第一趟摩天轮","全家一起坐上了回家的电车"]
const TASKS := [
	["捡起散落的苹果","装好第二筐苹果","接过苹果车","护送果车，赶走贪吃怪"],
	["找到小齿轮","找到钟摆","带上发条","修好大钟，打败鼓手首领"],
	["捡起修桥木板","接应迷路的乡亲","送乡亲到路口","修好桥栏，挡住两波追兵"],
	["找到备用保险丝","接通第一路电源","接通水车电源","修理摩天轮","打开总开关，赶走捣蛋鬼"],
	["金钥匙","双风车田","钟楼高台","双轮工坊","星灯乐园","大脚怪"]
]
const LABELS := [
	["苹果篮","第二筐苹果","苹果车","花园庄园"],
	["小齿轮","钟摆","发条","钟楼高台"],
	["木板","乡亲","安全路口","木桥巷"],
	["保险丝","电箱","水车电箱","维修箱","总开关"]
]
const ROAD_TOWERS := [3,6,9,12,15]
# 每个街区选一处岔路、桥头或广场。坐标与铺路脚本使用同一张全镇图。
const JUNCTIONS := [
	[[486,444],[545,425],[630,384],[793,475],[722,361],[884,456]],
	[[78,802],[139,755],[209,829],[164,686],[205,686],[314,719]],
	[[148,494],[246,522],[335,510],[246,573],[321,573],[385,532]],
	[[98,385],[194,356],[278,254],[348,355],[167,300],[289,369]],
	[[118,201],[189,222],[304,98],[350,164],[75,164],[300,106]],
	[[652,106],[763,207],[849,209],[700,290],[793,286],[593,197]],
	[[1216,163],[1276,175],[1367,123],[1333,234],[1212,264],[1417,176]],
	[[1220,342],[1315,304],[1376,388],[1405,491],[1296,414],[1189,472]],
	[[945,471],[922,554],[976,614],[1014,521],[1210,521],[996,393]],
	[[1243,607],[1264,684],[1353,689],[1435,685],[1270,771],[1383,837]],
	[[460,724],[493,665],[478,598],[554,736],[592,657],[640,740]],
	[[692,814],[710,890],[810,839],[782,794],[894,872],[552,869]]
]
const BOSSES := ["贪吃怪","鼓手首领","桥头队长","捣蛋鬼","大脚怪"]
const KEEP := Vector2(110,42)

var story: int
var seed_value: int
var points: Array[Vector2] = []
var zones := []
var routes: Array[PackedVector2Array] = []
var towers: Array[Vector2] = []
var supplies: Array[Vector2] = []
var train: TrainRoutes

# 地标不动，每段从可向前衔接的街口抽取。用独立随机流，战斗和开箱无法改变路线。
func _init(town: Town, id: int, value: int, is_legacy := false) -> void:
	story=id
	seed_value=value
	var rng := RandomNumberGenerator.new()
	rng.seed=value
	var stops: Array
	var detours := {}
	match story:
		APPLES:
			stops=[[[78,802],[133,844],[150,881]],[[139,755],[205,686],[209,829]],
				[[142,567],[223,628],[246,573],[321,573]],2]
			detours[3]=[[180,516],[246,522],[335,510]]
		CLOCK:
			stops=[[[139,755],[258,745],[314,719]],[[161,314],[246,476],[348,355]],
				[[350,164],[456,188],[483,267],[545,279]],5]
			detours[3]=[[652,106],[704,183],[654,204]]
		BRIDGE:
			stops=[[[205,686],[340,835],[321,573]],[[478,598],[460,724],[575,658]],
				[[793,475],[842,605],[857,365]],8]
			detours[3]=[[922,554],[945,471],[976,614]]
		PARK:
			var station := 4 if rng.randi()%2 else 5
			stops=[[[161,314],[246,476],[348,355]],station,7,[[1243,607],[1376,603],[1433,581]],9]
			detours[2]=[[1112,264],[1084,393]]
			detours[4]=[[1264,684],[1353,689],[1435,685]]
		TRAIN:
			stops=[0,4,5,7,9,11]
			detours={0:[[314,719],[460,724],[478,598],[554,713]],1:[[348,355],[457,310],[483,267]],
				2:[[501,87],[456,188],[593,197]],3:[[1084,393],[1112,264]],
				4:[[1243,607],[1376,603],[1433,581]],5:[[810,839],[894,872],[904,787]]}
	# 老存档先按原有顺序定位宝箱，避免读档后营地或奖励被移动。
	if not is_legacy:
		match story:
			APPLES:
				stops[1]=[[139,755],[205,686],[209,780]]
				stops[2]=[[164,611],[223,628],[246,573],[273,575]]
				detours[3]=[[232,546],[246,522],[266,526]]
			CLOCK:
				stops[1]=[[238,414],[246,476],[348,355]]
				stops[2]=[[400,239],[456,188],[483,267],[545,279]]
			PARK:
				stops[0]=[[194,439],[246,476],[348,355]]
				detours[4]=[[1321,709],[1353,689],[1402,705]]
				if stops[1]==4:
					stops[0]=[[100,415],[183,450],[202,405]]
					detours[1]=[[112,221]]
			TRAIN:
				train=TrainRoutes.new(rng)
				train.arrange(town,C.STATIONS)
	var previous := C.orchard_start()
	var weights := {}
	for i in stops.size():
		var stop = stops[i]
		var point: Vector2
		if stop is int:
			point=town.devices.get(stop,C.zone(stop)) if story in [TRAIN,PARK] else C.zone(stop)
			zones.append(stop)
		else:
			point=_pick(town,rng,stop)
			zones.append(C.nearest_zone(point))
		points.append(point)
		var route := PackedVector2Array()
		if train:
			route=train.paths[stop]
		elif i in detours:
			var via := _pick(town,rng,detours[i])
			route=town.path(previous,via)
			route.append_array(town.path(via,point))
		else:
			route=town.path(previous,point)
		routes.append(_forward(route))
		previous=point
		# 只在排本局推荐路线时抬高来路的通行代价，人物仍能自由返回。
		if not train and i<stops.size()-1:
			_avoid_return(town,routes[-1],weights)
	for tile in weights:
		town.nav.set_point_weight_scale(tile,weights[tile])
	_scatter(town,rng)
	_exploration(town,is_legacy)
	if is_legacy and story==TRAIN:
		rng.seed=value
		train=TrainRoutes.new(rng)
		arrange_train(town,[],0)

func arrange_train(town: Town, lights: Array, goal: int) -> void:
	if not train:
		return
	var order := lights.duplicate()
	if goal in C.STATIONS and goal not in order:
		order.append(goal)
	for id in C.STATIONS:
		if id not in order:
			order.append(id)
	if train.order==order:
		return
	train.arrange(town,order)
	for i in zones.size():
		routes[i]=_forward(train.paths[zones[i]])

func _avoid_return(town: Town, route: PackedVector2Array, original: Dictionary) -> void:
	for i in range(0,route.size()-2):
		var at := Vector2i((route[i]/town.cell).floor())
		for x in range(-2,3):
			for y in range(-2,3):
				var tile := at+Vector2i(x,y)
				if not town.nav.is_in_boundsv(tile):
					continue
				if not original.has(tile):
					original[tile]=town.nav.get_point_weight_scale(tile)
				var cost := 65.0 if x==0 and y==0 else 4.0
				town.nav.set_point_weight_scale(tile,maxf(cost,town.nav.get_point_weight_scale(tile)))

func _pick(town: Town, rng: RandomNumberGenerator, candidates: Array) -> Vector2:
	var chosen: Array=candidates[0] if candidates.size()==1 else candidates[rng.randi_range(0,candidates.size()-1)]
	return town.safe(C.world(chosen[0],chosen[1]))

# 两段寻路在路口可能走进同一条小巷。若路口被经过两次，剪掉中间的回头路。
func _forward(path: PackedVector2Array) -> PackedVector2Array:
	var last := {}
	for i in path.size():
		last[path[i]]=i
	var result := PackedVector2Array()
	var at := 0
	while at<path.size():
		result.append(path[at])
		at=last[path[at]]+1
	return result

func _scatter(town: Town, rng: RandomNumberGenerator) -> void:
	var path := PackedVector2Array()
	for leg in routes:
		path.append_array(leg)
	if path.is_empty():
		return
	var count: int=ROAD_TOWERS[story]
	for i in count:
		var fraction := (i+rng.randf_range(0.28,0.72))/count
		var center := roundi(path.size()*fraction) if i>0 else mini(24,path.size()/7)
		var point := _verge(town,path,center,105,rng)
		towers.append(point)
	for i in count*2:
		var center := roundi(path.size()*(i+0.5)/(count*2))
		supplies.append(_verge(town,path,center,75,rng))

func _verge(town: Town, path: PackedVector2Array, center: int, width: int, rng: RandomNumberGenerator) -> Vector2:
	var side := 1 if rng.randi()%2 else -1
	for n in 180:
		var index := clampi(center+(n/2 if n%2 else -n/2),1,path.size()-2)
		var road := path[index]
		var normal := path[index-1].direction_to(path[index+1]).orthogonal()
		for sign_dir in [side,-side]:
			var p: Vector2=road+normal*sign_dir*width
			if not town.free_at(p,Vector2(width*0.7,62)) or not town.can_see(road,p,Town.BODY) or town.near_steps(p):
				continue
			if absf(p.x/C.SCALE.x-C.river_x(p.y/C.SCALE.y))<53 or p.distance_to(C.orchard_start())<400:
				continue
			if points.any(func(q):return q.distance_to(p)<375) or towers.any(func(q):return q.distance_to(p)<560):
				continue
			if supplies.any(func(q):return q.distance_to(p)<255) or town.crates.any(func(q):return q.distance_to(p)<160):
				continue
			return p
	return path[clampi(center,0,path.size()-1)]

func _exploration(town: Town, is_legacy: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value^0x6912ab
	var districts := range(JUNCTIONS.size())
	if is_legacy:
		# 旧局守过的塔、未守的路边箱和复活点都留在原处，只补空白街区。
		for p in towers:
			districts.erase(C.nearest_zone(p))
	else:
		# 六个名额留给出发地和沿途。首塔为生存塔，果园另有一座攻击塔。
		var road := towers.duplicate()
		towers.clear()
		towers.append(road[0])
		var attack := 1 if Growth.tower_kind(seed_value,1)==1 else 2
		for i in range(1,6):
			if i==attack:
				continue
			if i<road.size():
				var slot := roundi(float(i)*(road.size()-1)/mini(5,road.size()-1))
				towers.append(road[slot])
			else:
				towers.append(_junction(town,rng,[2,3,10][i-3]))
		towers.insert(attack,_junction(town,rng,1,true))
	while towers.size()<Growth.TOWER_COUNT:
		if districts.is_empty():
			districts=range(JUNCTIONS.size())
		var zone: int=districts.pop_at(rng.randi_range(0,districts.size()-1))
		towers.append(_junction(town,rng,zone))

func _junction(town: Town, rng: RandomNumberGenerator, zone: int, is_start := false) -> Vector2:
	var candidates: Array=JUNCTIONS[zone].duplicate()
	if is_start:
		candidates.resize(3)
	var anchors := []
	while not candidates.is_empty():
		var xy: Array=candidates.pop_at(rng.randi_range(0,candidates.size()-1))
		anchors.append(C.world(xy[0],xy[1]))
	# 随机抽不到合适空地时，逐圈检查同街区的候选点，不把塔放在房门或桥面上。
	for trial in 400+anchors.size()*32*14:
		var at: Vector2
		var p: Vector2
		if trial<400:
			at=anchors[(trial/10)%anchors.size()]
			p=at+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(125,340+trial*1.5)
		else:
			var n := trial-400
			at=anchors[(n/32)%anchors.size()]
			p=at+Vector2.RIGHT.rotated((n%32)*TAU/32)*(165+95*(n/32/anchors.size()))
		var tile := Vector2i((p/town.cell).floor())
		if not town.nav.is_in_boundsv(tile) or town.nav.is_point_solid(tile):
			continue
		p=town.nav.get_point_position(tile)
		if C.nearest_zone(p)!=zone or town.near_steps(p) or absf(p.x/C.SCALE.x-C.river_x(p.y/C.SCALE.y))<53:
			continue
		if p.y>Town.RAIL_Y-260 or not town.clear_box(Rect2(p-Vector2(132,106),Vector2(264,212))):
			continue
		if not town.free_at(p,Vector2(80,62)) or (trial<400 and not town.can_see(at,p,Town.BODY)):
			continue
		if points.any(func(q):return q.distance_to(p)<400) or towers.any(func(q):return q.distance_to(p)<850):
			continue
		if supplies.any(func(q):return q.distance_to(p)<380) or town.crates.any(func(q):return q.distance_to(p)<280):
			continue
		if town.back_doors.any(func(q):return q.distance_to(p)<285):
			continue
		if is_start and p.distance_to(C.orchard_start())>2250:
			continue
		var path := town.path(C.orchard_start() if is_start else C.zone(zone),p)
		if path.is_empty() or (is_start and path.size()>70):
			continue
		return p
	push_error("没有找到守塔空地 %d，种子 %d"%[zone,seed_value])
	return town.safe(C.zone(zone))

func step(run) -> int:
	if story!=TRAIN:
		return run.chapter
	if not run.is_key:
		return 0
	for station in C.STATIONS:
		if station not in run.lights:
			return zones.find(station)
	return 5 if run.is_fair else 4

func completed(run, index: int) -> bool:
	if story!=TRAIN:
		return index<run.chapter or run.is_won
	return [run.is_key,4 in run.lights,5 in run.lights,7 in run.lights,run.is_fair,run.is_boss][index]

func start_point(run) -> Vector2:
	if run.camp>=0:
		return towers[run.camp]
	if story!=TRAIN and run.chapter>0:
		return points[run.chapter-1]
	return C.orchard_start() if run.last==1 else C.zone(run.last)

# 偏航后接回前方路线。离开路线很远时从当前位置重新寻路。
func follow(town: Town, run, p: Vector2, end: Vector2) -> PackedVector2Array:
	var index := step(run)
	if story==TRAIN and end in points:
		index=points.find(end)
	if end!=points[index]:
		return town.path(p,end)
	var route := routes[index]
	var nearest := -1
	var dist := 1100.0*1100.0
	for j in route.size():
		var d := p.distance_squared_to(route[j])
		if d<=dist:
			nearest=j
			dist=d
	if nearest<0 or nearest+12>=route.size():
		return town.path(p,end)
	var join := nearest+6
	var link := town.path(p,route[join])
	link.append_array(route.slice(join+1))
	return link

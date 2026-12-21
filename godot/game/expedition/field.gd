extends "res://game/terrain.gd"

const Plan := preload("res://game/expedition/plan.gd")
const CENTER := Vector2(672,417)
# 所有攻击、碰撞和绳圈共用脚下的投影。
const PLANE := Vector2(1.0,0.68)
const ROPE := 224.0
const CART_HOME := Vector2(215,414)
const RADIUS := Vector2(648,381)
const ENTRY := Vector2(672,628)
var escort_stops := PackedVector2Array()
var escort_path := PackedVector2Array()
const LAYOUTS := [
	[[-230,-125],[228,127]],
	[[-258,122],[235,-130]],
	[[-207,-135],[218,-125],[0,137]],
	[[-155,135],[205,-137],[250,148]],
	[[-244,-121],[-235,147],[208,122]],
	[[-325,-121],[0,-112],[291,132]],
	[[-301,-122],[301,-122],[0,136]],
	[[-191,-124],[191,121],[-191,125],[191,-116]],
	[[-351,-133],[-108,-126],[242,129]],
	[[-321,140],[62,-125],[327,146]]
]
# 果园的折返路、钟楼的柱间空地、桥口两侧的栏杆和工坊横巷各用一组布局。
const DISTRICTS := [
	[0,2,6,9], [1,3,4,5,9], [0,2,5,9], [0,1,4,8],
	[1,2,3,6,9], [0,1,6,7], [0,4,6,7], [2,3,5,8],
	[0,1,4,6,7], [1,3,6,9], [0,3,5,8], [0,1,6,8]
]
var start_at := CENTER
var chest := Vector2.ZERO
var post := Vector2.ZERO
var lever := Vector2.ZERO
var cart := Vector2.ZERO
var covers: Array = []
var pads: Array[Vector2] = []
var covered := {}
var route_points := PackedVector2Array()
var layout: int
var is_mirrored := false
var goal := Vector2.ZERO
var is_town_box := false
var apples: Array[Vector2] = []
var gate := Rect2()
var attempt := 0
var fruit := CART_HOME
var border := PackedVector2Array()
const ATTEMPTS := 5

func _init(plan: Plan, lane := 0, guarantee := false, hints := {}) -> void:
	if plan.town:
		_street(plan,hints)
		return
	for i in ATTEMPTS+1:
		attempt=i
		if i>0:
			nav=AStarGrid2D.new()
			obstacles.clear()
			solids.clear()
			gates.clear()
			covers.clear()
			pads.clear()
			start_at=CENTER
			gate=Rect2()
		_generate(plan,lane,guarantee,hints)
		if connected():
			return
	push_error("保底战场不可达 "+plan.tag)

# 直接共享镇上的寻路网格、碰撞分桶和门闩，出生点用地标附近的可走地面。
var is_street := false
var center := CENTER

func _street(plan: Plan, hints: Dictionary) -> void:
	is_street=true
	center=plan.center
	start_at=center
	area_id=plan.zone
	bounds=plan.town.bounds
	nav=plan.town.nav
	cell=plan.town.cell
	solids=plan.town.solids
	obstacles=plan.town.obstacles
	gates=plan.town.gates
	var origin := center-CENTER
	for y in range(106,752,67):
		for x in range(86,1270,84):
			var p := origin+Vector2(x,y)
			if free_at(p,Vector2(25,20)) and (can_see(center,p,BODY) or not path(center,p).is_empty()):
				pads.append(p)
	# 可站立不代表能看清。按前景的画面占地预留可见位置，避免箱子叠在树冠和屋顶上。
	for obj in plan.town.visible(origin,CENTER*2):
		if obj.depth<0 or obj.width<80:
			continue
		var large: bool=obj.art in ["homes","shops","major","buildings","moving"]
		var w: float=obj.width
		var height := w*(1.26 if large else 1.07)
		if obj.art=="rail" or obj.art=="street" or obj.art=="forest" and obj.index==5:
			height=w*0.57
		var foot: Vector2=obj.pos
		var mask := Rect2(foot-Vector2(w*0.51+40,height),Vector2(w*1.02+80,height+6))
		for pt in pads:
			if mask.has_point(pt):
				covered[pt]=true
	# 门口和水轮旁可能只剩一侧可走。所有落点都从同一片可走区域选。
	var random := plan.rng("roadside")
	var side := 1 if random.randi()%2 else -1
	if plan.is_tower:
		post=center
	if plan.mechanism()!="":
		var offset := 0.0
		var key: String={"草捆":"hay","水闸":"valve","桥栏":"rail"}.get(plan.mechanism(),"")
		if hints.has(key):
			offset=166 if hints[key]==1 else -166
		lever=_spot(center+Vector2(offset,-85),[post])
	if plan.has_power_box():
		# 大路接镇上现有的电箱。岔路离主电箱较远，须在本段内放一只分闸。
		var device: Vector2=plan.town.devices[plan.zone]
		is_town_box=((device-center)/RADIUS).length()<0.84 and free_at(device) and not path(center,device).is_empty()
		goal=device if is_town_box else _spot(center+Vector2(193,78),[post,lever])
		if plan.mechanism()=="电箱":
			lever=goal
		elif lever.distance_to(goal)<133:
			lever=_spot(center-Vector2(145,57),[goal,post])
	if plan.activity!="challenge" and (plan.has_chest() or hints.get("guarantee",false)):
		chest=_spot(center+Vector2(-side*random.randf_range(210,330),random.randf_range(35,168)),[lever,post,goal])
	if plan.is_boss and plan.story==0:
		fruit=_spot(center+Vector2(-220,97),[lever])
	if plan.objective()!="" and goal==Vector2.ZERO:
		goal=lever if lever!=Vector2.ZERO else _spot(center+Vector2(130,65),[chest,post])
	# 不用为了最后一颗苹果折返。没来得及捡的会在清场时由果农一起装筐。
	if plan.story==Plan.Stories.APPLES and plan.stage<=2 and plan.activity!="challenge":
		var avoid := [chest,goal,post,lever]
		for delta in [Vector2(-293,-93),Vector2(240,-67),Vector2(14,198)]:
			var apple := _spot(center+delta,avoid)
			apples.append(apple)
			avoid.append(apple)
	pads=pads.filter(func(p):return p.distance_to(post)>85 and p.distance_to(chest)>85 and p.distance_to(lever)>74)
	if plan.story==Plan.Stories.BRIDGE and plan.activity=="fight":
		var first := _spot(center+Vector2(12,86),[lever,chest,goal])
		escort_stops.append(first)
		escort_stops.append(_spot(center+Vector2(278,0),[first,lever,chest,goal]))

func _spot(preferred: Vector2, avoid: Array) -> Vector2:
	var best := center
	var distance := INF
	for p in pads:
		var score := p.distance_to(preferred)
		if covered.has(p):
			score+=960
		# 不把互动点放在圈边、门中或另一件互动道具的贴图上。
		score+=maxf(0,((p-center)/RADIUS).length()-0.68)*920
		for q: Vector2 in avoid:
			if q!=Vector2.ZERO:
				score+=maxf(0,167-p.distance_to(q))*5
		if score<distance:
			best=p
			distance=score
	return best

func drop_basket(direction: float) -> Vector2:
	if not is_street:
		return Vector2(152 if direction<0 else 1188,414)
	return _spot(center+Vector2(-470 if direction<0 else 470,105),[lever,fruit])

func _generate(plan: Plan, lane: int, guarantee: bool, hints: Dictionary) -> void:
	start(Vector2(1344,756),Vector2(22,16))
	area_id=plan.zone
	var fallback := attempt==ATTEMPTS
	var random := plan.rng("geometry" if attempt==0 else "geometry/%d"%attempt)
	is_mirrored=random.randi()%2==0
	var sign_x := -1 if is_mirrored else 1
	var left := 97
	var right := 1247
	# 河岸有四种桥口宽度，保留通行和侧闪的中线。
	if area_id==8:
		var half: int= [126,99,118,121][plan.bridge]
		obstacle(Rect2(0,0,672-half,207))
		obstacle(Rect2(672+half,0,672-half,207))
		obstacle(Rect2(672-half,0,2*half,145))
	else:
		obstacle(Rect2(0,0,1344,189 if area_id==5 else 161))
	if area_id==0:
		obstacle(Rect2(0,166,136,235))
	obstacle(Rect2(0,0,left,756))
	obstacle(Rect2(right,0,1344-right,756))
	obstacle(Rect2(0,674,1344,82))
	for corner in [Rect2(0,0,243,212),Rect2(1115,0,229,216),Rect2(0,593,212,163),Rect2(1110,585,234,171)]:
		obstacle(corner)

	var side := 1 if plan.rng("post").randi()%2 else -1
	var chest_rng := plan.rng("chest")
	if plan.is_tower:
		post=CENTER+Vector2(side*342,0 if fallback else random.randi_range(-33,27))
		start_at=post+Vector2(-side*114,20)
		obstacle(Rect2(post-Vector2(37,27),Vector2(74,47)))
	if plan.has_chest() or guarantee:
		chest=CENTER+Vector2(-side*chest_rng.randi_range(402,468),chest_rng.randi_range(-50,50))
	if plan.mechanism()!="":
		lever=CENTER+Vector2(random.randi_range(-50,50),-171)
		if hints.has("hay") and plan.mechanism()=="草捆":
			lever.x+=-172 if hints.hay==0 else 172
		if hints.has("valve") and plan.mechanism()=="水闸":
			lever.x+=-201 if hints.valve==0 else 201
	if plan.is_escort():
		cart=Vector2(205, (302 if lane==0 else 536) if plan.is_tower else 388+lane*66)
		# 护送队伍沿整条横巷走。红箱放在巷道另一侧，保留进出队伍的空地。
		if chest!=Vector2.ZERO:
			chest.y=548 if cart.y<417 else 278
	# 上下两排留出贯通小巷，护送车不用穿越掩体。
	var pool: Array=DISTRICTS[area_id]
	layout=pool[random.randi_range(0,pool.size()-1)]
	if not fallback and plan.mechanism()=="水闸":
		var sluice := Vector2(lever.x,352)
		var area := Rect2(sluice-Vector2(71,19),Vector2(142,31))
		if (post==Vector2.ZERO or area_distance(sluice,post)>ROPE+70) and not area.grow(60).has_point(start_at):
			gate=area
			set_gate("water",gate,true)
	for pair in ([] if fallback else LAYOUTS[layout]):
		var p := CENTER+Vector2(pair[0]*sign_x+random.randi_range(-30,30),pair[1]+random.randi_range(-15,15))
		var kind := random.randi_range(3,5)
		if area_id in [3,5,6,11] and kind==5:
			kind=3
		elif area_id==8 and kind==5:
			kind=4
		var width := 90.0 if kind==5 else float(random.randi_range(138,187))
		var box := Rect2(p-Vector2(width/2,27),Vector2(width,33))
		if box.grow(41).has_point(ENTRY) or not clear_box(box.grow(8)):
			continue
		if gate.has_area() and box.grow(72).intersects(gate):
			continue
		if post!=Vector2.ZERO and area_distance(post,p)<ROPE+90:
			continue
		if lever!=Vector2.ZERO and box.grow(109).has_point(lever):
			continue
		if chest!=Vector2.ZERO and box.grow(117).has_point(chest):
			continue
		if plan.is_escort() and box.grow(52).has_point(Vector2(p.x,cart.y)):
			continue
		if plan.is_boss and covers.size()>=2:
			continue
		obstacle(box)
		covers.append({"at":p,"id":kind,"width":width})
	if covers.is_empty():
		var rock := Vector2(672,272 if cart.y>460 else 563)
		obstacle(Rect2(rock-Vector2(74,27),Vector2(148,33)))
		covers.append({"at":rock,"id":3,"width":148})
	if (plan.is_boss and plan.story==2 and hints.has("rail")) or hints.has("barricade"):
		var barrier := Vector2(282 if hints.get("rail",0)==0 else 1062,432)
		if clear_box(Rect2(barrier-Vector2(88,38),Vector2(176,65))) and barrier.distance_to(chest)>150 and barrier.distance_to(post)>170 and cart==Vector2.ZERO:
			obstacle(Rect2(barrier-Vector2(70,25),Vector2(140,30)))
			covers.append({"at":barrier,"id":4,"width":140.0})
	if plan.objective()!="":
		goal=lever
		if lever==Vector2.ZERO:
			# 避开出场人物和哨塔，给剧情物留一小块空地。
			var spots := [Vector2(460,405),Vector2(887,421),Vector2(535,448),Vector2(811,386)]
			for p: Vector2 in Plan.shuffled(spots,plan.rng("objective")):
				if p.distance_to(chest)<168 or p.distance_to(post)<236 or p.distance_to(start_at)<122:
					continue
				if clear_box(Rect2(p-Vector2(61,58),Vector2(122,89))):
					goal=p
					break
			if goal==Vector2.ZERO:
				goal=CENTER+Vector2(-side*132,0)
	if plan.is_escort():
		route_points=PackedVector2Array([cart,Vector2(1084,cart.y)])
	for y in [197,262,353,438,546,642]:
		for x in [131,260,415,559,673,800,943,1080,1210]:
			var p := Vector2(x,y)
			if free_at(p,Vector2(26,17)) and p.distance_to(chest)>98 and p.distance_to(lever)>80 and p.distance_to(goal)>90:
				pads.append(p)
	if area_id==8:
		pads.append(Vector2(672,192))

static func area_distance(a: Vector2, b: Vector2) -> float:
	return ((a-b)/PLANE).length()

func in_ring(p: Vector2) -> bool:
	return post!=Vector2.ZERO and area_distance(p,post)<=ROPE+0.001

func guard_spot(foot: Vector2) -> Vector2:
	# 从玩家近侧进圈，避开塔身、机关和箱子。窄巷里只选能走到的位置。
	var best := post
	var score := INF
	for delta: Vector2 in [Vector2(-128,36),Vector2(128,36),Vector2(-134,-44),Vector2(134,-44),
			Vector2(-84,93),Vector2(84,93),Vector2(0,104),Vector2(-111,0),Vector2(111,0)]:
		var p := post+delta
		if not in_ring(p) or not free_at(p) or not can_see(post,p,BODY):
			continue
		var cost := area_distance(foot,p)
		for prop: Vector2 in [chest,lever,goal]:
			if prop!=Vector2.ZERO:
				cost+=maxf(0,125-p.distance_to(prop))*4
		if cost<score and not path(foot,p).is_empty():
			best=p
			score=cost
	return best

func arrivals(plan: Plan, wave_id: int, player: Vector2, amount: int) -> Array:
	var result := []
	var candidates := Plan.shuffled(pads,plan.rng("spawn/%d"%wave_id))
	# 普通波从一到两条巷口进场，玩家可借掩体把它们引成一队。留一个侧翼给快怪或投手。
	if plan.formation!="":
		var group := _patrol_positions(candidates,player,amount,plan.formation)
		if group.size()==amount:
			return group
	if amount>=5 and not plan.is_elite and not plan.is_boss and not (plan.is_tower and wave_id>=2):
		var near := candidates.filter(func(p):return area_distance(player,p)>=365 and area_distance(player,p)<665)
		if not near.is_empty():
			var anchor: Vector2=near[0]
			var flank := near.filter(func(p):return area_distance(anchor,p)>360)
			var other: Vector2=anchor if flank.is_empty() else flank[0]
			# 先排除玩家脚边的点，再分主队和侧翼，避免主队名额被无效点占去后散到四角。
			var line := candidates.filter(func(p):return area_distance(player,p)>=365 and area_distance(anchor,p)<272)
			var side := candidates.filter(func(p):return area_distance(player,p)>=365 and area_distance(other,p)<223)
			candidates=[anchor]+line.slice(0,amount-2)+[other]+side+near+candidates
	if area_id==8 and not plan.town:
		var bridge_mouth := Vector2(672,192)
		if not plan.is_boss:
			candidates.push_front(bridge_mouth)
	# 不让首领或精英从顶部的任务横幅背后出现。
	if plan.is_boss or (plan.is_elite and wave_id==0):
		var open := candidates.filter(func(p):return p.y>=center.y-110 and p.y<=center.y+196)
		candidates=open+candidates
	for p: Vector2 in candidates:
		if area_distance(player,p)<365 or (post!=Vector2.ZERO and area_distance(p,post)<295):
			continue
		if result.any(func(at):return area_distance(p,at)<131):
			continue
		result.append(p)
		if result.size()==amount:
			break
	# 卡在狭窄角落时仍保留四身位的出生距离，只缩小敌人之间的间隔。
	if result.size()<amount:
		for y in range(210,641,65):
			for x in range(136,1210,90):
				var p := Vector2(x,y)+(center-CENTER if plan.town else Vector2.ZERO)
				if not free_at(p) or area_distance(player,p)<365 or area_distance(post,p)<295 and post!=Vector2.ZERO:
					continue
				if plan.town and path(player,p).is_empty():
					continue
				if result.any(func(at):return area_distance(p,at)<88):
					continue
				result.append(p)
				if result.size()==amount:
					return result
	return result

# 用和近战命中相同的视线，把扇形截在掩体边沿。
func sight_end(from: Vector2, to: Vector2) -> Vector2:
	if can_see(from,to):
		return to
	var a := from
	var b := to
	for i in 9:
		var middle := (a+b)*0.5
		if can_see(from,middle):
			a=middle
		else:
			b=middle
	return a

func connected() -> bool:
	if not free_at(start_at) or (covers.is_empty() and not is_street) or pads.size()<14:
		return false
	var targets := [chest,lever,cart,goal]
	if not is_street:
		# 旧战场的木塔本身是障碍。全镇地图可以站在哨塔中心。
		targets.append(ENTRY)
	if post!=Vector2.ZERO:
		targets.append(post+Vector2(0,64) if not is_street else post)
	for at in targets:
		if at!=Vector2.ZERO and (not free_at(at) or path(start_at,at).is_empty()):
			return false
	if cart!=Vector2.ZERO and not can_see(cart,route_points[-1],Vector2(56,38)):
		return false
	return true


func _patrol_positions(candidates: Array, player: Vector2, count: int, formation: String) -> Array:
	var spots := candidates.filter(func(p):return area_distance(player,p)>=520 and area_distance(player,p)<1030)
	if spots.size()<count:
		return []
	var anchor: Vector2=spots[0]
	var flank := anchor
	for p: Vector2 in spots:
		if area_distance(p,anchor)>area_distance(flank,anchor):
			flank=p
	var result := []
	for i in count:
		var target := anchor
		if (formation=="split" and i%2==1) or (formation=="support" and i>=mini(4,count-1)) or (formation=="cluster" and i==count-1):
			target=flank
		var best := Vector2.INF
		var cost := INF
		for p: Vector2 in spots:
			var distance := area_distance(p,target)
			if distance<cost and not result.any(func(q):return area_distance(q,p)<235):
				best=p
				cost=distance
		if not best.is_finite():
			return []
		result.append(best)
	return result

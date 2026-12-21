extends RefCounted

const Plan := preload("res://game/expedition/plan.gd")
const Kit := preload("res://game/expedition/loadout.gd")
const Battle := preload("res://game/expedition/battle.gd")
const Indoor := preload("res://game/expedition/indoor.gd")
const Progress := preload("res://game/expedition/progress.gd")
const Room := preload("res://game/room.gd")
const C := Plan.C
const PHASES := ["intro","station","fork","inside","house","boss","fight","box","draft","lost","won","swap","walk","arrival"]
const REWARDS := ["basic","survive","attack","summon","forge","gift","elite"]
const SAVED := ["story","stage","seed_value","is_family","phase","station","route","offers","options","redrawn",
	"lights","flags","history","kills","elapsed","retries","room_id","position_inside","rooms",
	"rewards","checkpoint","is_visited","swap_item","previous","ordinary_since_box"]
var kit: Kit
var plan: Plan
var battle: Battle
var room: Room
var story := 0
var stage := 1
var seed_value := 0
var is_family := false
var phase := "intro"
var station := -1
var route := "road"
var offers: Array = []
var options: Array = []
var redrawn := false
var lights: Array = []
var flags := {}
var history: Array = []
var kills := 0
var elapsed := 0.0
var retries := 0
var room_id := -1
var position_inside := Vector2.ZERO
var rooms: Array = []
var rewards: Array = []
var checkpoint := {}
var is_visited := false
var swap_item := ""
var previous := ""
var ordinary_since_box := 0
var is_dirty := true
var voice := ""

func _init(id := 0, hero := 0, alt := false, family := false, number := 1) -> void:
	story=id
	kit=Kit.new(hero,alt)
	is_family=family
	seed_value=number
	plan=Plan.new(story,stage,number)

func _enter(mode: String, choices: Array = []) -> void:
	phase=mode
	options=choices.duplicate()
	is_dirty=true

func _start_stage() -> void:
	battle=null
	checkpoint={}
	kit.shield=0
	station=-1
	route="road"
	offers.clear()
	rooms.clear()
	room_id=-1
	room=null
	is_visited=false
	if story==4 and stage in [2,3,4]:
		var stations := C.STATIONS.filter(func(id):return id not in lights)
		if stations.size()>1:
			plan=null
			_enter("station",stations)
			return
		station=stations[0]
	_choose_path()

func _choose_path() -> void:
	plan=Plan.new(story,stage,seed_value,station)
	offers=plan.branches(kit.extras)
	if offers.is_empty():
		_prepare("road")
	elif plan.room>=0 and not plan.is_station:
		# 先接应乡亲、装钟摆或开水闸，再让玩家选路。三电站先选风险。
		rooms.append(plan.room)
		_next_room()
	else:
		_enter("fork",offers)

func _prepare(choice: String) -> void:
	route=choice
	plan=Plan.new(story,stage,seed_value,station,route)
	if plan.room>=0 and not is_visited:
		rooms.append(plan.room)
	if route=="house":
		rooms.append(plan.side)
	_next_room()

func _next_room() -> void:
	if not rooms.is_empty():
		room_id=rooms.pop_front()
		room=Room.new(room_id)
		position_inside=room.front
		_enter("inside")
		return
	if room_id==plan.room and room_id>=0 and not is_visited:
		is_visited=true
		if not plan.is_station and not offers.is_empty():
			room=null
			room_id=-1
			_enter("fork",offers)
			return
	room=null
	room_id=-1
	if plan.is_indoor_only:
		_finish_stage()
	elif plan.is_boss:
		_enter("boss",["迎战"+Plan.Stories.BOSSES[story]])
		voice="leader"+str(story) if story<4 else "boss"
	else:
		_battle()

func _battle() -> void:
	if not plan.is_tower and not plan.is_elite and not plan.is_boss:
		flags.guarantee=ordinary_since_box>=1 or kit.extras>=2 and stage in Plan.RISKS[story] or flags.get("oil",false)
	checkpoint={"build":kit.snapshot(),"flags":flags.duplicate(true)}
	battle=Battle.new(plan,kit,flags)
	for key in ["shield","barricade","lure","scout","hay","guarantee","pendulum"]:
		flags.erase(key)
	if not plan.town or plan.mechanism()=="水闸":
		flags.erase("valve")
	if plan.town:
		flags.erase("ward")
		if plan.is_tower:
			flags.erase("fuse")
	if battle.field.chest!=Vector2.ZERO and not plan.is_tower and not plan.is_elite:
		flags.erase("oil")
	if plan.is_escort():
		# 全镇路线读档时还要用上下巷还原当前路口和掉落。
		if not plan.town:
			flags.erase("lane")
		flags.erase("ward")
	if plan.is_station:
		voice={4:"hay",5:"bell",7:"valve"}[station]
	elif plan.is_tower:
		voice=""
	elif stage==1:
		voice="attack" if story!=4 else "pot"
	elif plan.is_boss:
		voice=""
	_enter("fight")

func retry() -> void:
	if phase!="lost" or not is_family or checkpoint.is_empty():
		return
	retries+=1
	kit.restore(checkpoint.build.duplicate(true))
	kit.hp=kit.maximum()
	battle=Battle.new(plan,kit,checkpoint.flags)
	_enter("fight")
	voice="back"

func _finish_stage() -> void:
	if battle:
		kills+=battle.kills
		if not plan.is_tower and not plan.is_elite:
			ordinary_since_box=0 if battle.field.chest!=Vector2.ZERO else ordinary_since_box+1
	var result := plan.task()
	if story==0 and stage<=2:
		flags.apples=stage
	elif story==4 and stage==1:
		flags.train_key=true
	elif story in [3,4] and stage==5:
		flags.power=true
	if route=="house" and not result.is_empty():
		result+="（屋里帮了忙）"
	history.append({"zone":plan.zone,"path":"boss" if plan.is_boss else route,"name":plan.title(),
		"hp":kit.hp,"maximum":kit.maximum(),"cards":[],"task":result,"extra":route=="elite" or (route=="tower" and battle.is_defended),
		"seconds":battle.combat_seconds if battle else 0.0,"damage":battle.total_damage if battle else 0,
		"supply":battle.supply if battle else ""})
	if plan.is_station:
		lights.append(station)
		voice="all_lit" if lights.size()==3 else {4:"windmill",5:"clock",7:"water"}[station]
	if plan.is_boss:
		_enter("won")
		return
	if route=="elite":
		rewards.append("elite")
	elif route=="tower" and battle.is_defended:
		rewards.append(["survive","attack","summon"][plan.tower])
	if plan.has_draft():
		rewards.append("basic")
	if stage==3:
		rewards.append_array(["forge","gift"])
	_next_reward()

func _next_reward() -> void:
	redrawn=false
	if rewards.is_empty():
		stage+=1
		_start_stage()
		return
	var choices := kit.draft(plan,rewards[0])
	_enter("draft",choices)

func reroll() -> void:
	if phase!="draft" or kit.is_rerolled or rewards[0] not in ["basic","survive","attack","summon"]:
		return
	kit.is_rerolled=true
	redrawn=true
	_enter("draft",kit.draft(plan,rewards[0],true))

func _collect(key: String) -> void:
	if key in Kit.RELICS and kit.relics.size()==3:
		swap_item=key
		previous="draft"
		_enter("swap",kit.relics+["保留原物"])
		return
	if key!="":
		kit.grant(key)
		history[-1].cards.append(key)
		history[-1].hp=kit.hp
		history[-1].maximum=kit.maximum()
	var reward: String=rewards.pop_front()
	if reward=="basic":
		kit.mastery+=1
	elif reward in ["survive","attack","summon","elite"]:
		kit.extras+=1
	_next_reward()

func _open_box() -> void:
	var items := Plan.shuffled(Kit.SUPPLIES,plan.rng("contents"))
	_enter("box",["苹果"] if plan.is_tower else items.slice(0,2))

func _item(key: String, source: String) -> bool:
	if key=="":
		return true
	if kit.pocket!="":
		swap_item=key
		previous=source
		_enter("swap",["换成"+key,"保留"+kit.pocket])
		return false
	kit.pocket=key
	return true

func _take_box(item: String) -> void:
	battle.supply=item
	battle.is_box_open=true
	_enter("fight")

func _replace(index: int) -> void:
	var source := previous
	var key := swap_item
	swap_item=""
	previous=""
	if source=="draft":
		if index<3:
			kit.relics.remove_at(index)
			_collect(key)
		else:
			_collect("")
		return
	if index==0:
		kit.pocket=key
	if source=="house":
		_next_room()
	else:
		_take_box(key if index==0 else "")

func choose(index: int) -> void:
	if phase=="intro":
		_start_stage()
		return
	if index<0 or index>=options.size():
		return
	var item = options[index]
	match phase:
		"station":
			station=item
			_choose_path()
		"fork": _prepare(item)
		"boss": _battle()
		"house":
			var supply := Indoor.pocket(room_id,index)
			if not _item(supply,"house"):
				return
			Indoor.use(room_id,index,kit,flags)
			if room_id==5 and index==0:
				rooms.push_front(4)
			_next_room()
		"box":
			if item=="苹果":
				battle.eat(15)
			elif not _item(item,"box"):
				return
			_take_box(item)
		"swap": _replace(index)
		"draft": _collect(item)

func near_box() -> bool:
	if not battle or battle.is_box_open or battle.field.chest==Vector2.ZERO or plan.is_tower and not battle.is_defended:
		return false
	if Battle.Field.area_distance(battle.hero.pos,battle.field.chest)>=128:
		return false
	if plan.town and battle.is_cleared:
		return plan.town.can_see(battle.hero.pos,battle.field.chest)
	return not plan.town or battle.field.can_see(battle.hero.pos,battle.field.chest)

func beside_machine() -> bool:
	if not battle or battle.machine==Vector2.ZERO or Battle.Field.area_distance(battle.hero.pos,battle.machine)>=146:
		return false
	return not plan.town or battle.field.can_see(battle.hero.pos,battle.machine)

func near_machine() -> bool:
	return beside_machine() and battle.machine_ready()

func can_interact_inside() -> bool:
	return room!=null and position_inside.distance_to(room.loot)<118 and room.can_see(position_inside,room.loot)

func interact() -> void:
	if phase=="inside" and can_interact_inside():
		_enter("house",Indoor.ACTIONS[room_id])
	elif phase=="fight" and battle.dodge<=0:
		if near_box():
			_open_box()
		elif battle.is_cleared:
			exit_field()
		elif near_machine():
			battle.use_machine()
		elif battle.field.chest!=Vector2.ZERO and not battle.is_box_open:
			battle.message("走近红箱再打开" if not plan.is_tower else "守住哨塔后才能开箱")

func exit_field() -> void:
	if phase=="fight" and battle.is_cleared and battle.can_finish():
		_finish_stage()

func update(dt: float, movement: Vector2, fire: bool, sprint: bool) -> void:
	if phase=="inside":
		elapsed+=dt
		position_inside=room.slide(position_inside,movement*Vector2(1,0.7)*dt*kit.speed()*(1.38 if sprint else 1.0))
	if phase!="fight":
		return
	elapsed+=dt
	var cleared := battle.is_cleared
	battle.update(dt,movement,fire,sprint)
	if kit.hp<=0:
		_enter("lost")
		voice="lost"
	elif not cleared and battle.is_cleared:
		if plan.is_boss:
			_finish_stage()
		else:
			is_dirty=true

func snapshot() -> Dictionary:
	var state := {}
	for key in SAVED:
		state[key]=get(key)
	state.build=kit.snapshot()
	if battle:
		state.battle=Progress.combat(battle)
	return state.duplicate(true)

func _valid_state(data: Dictionary) -> bool:
	if data.seed_value<0 or data.seed_value>999999999 or data.kills<0 or data.retries<0 or data.elapsed<0:
		return false
	if not is_finite(data.elapsed) or not data.position_inside.is_finite() or not Progress.flags_ok(data.flags):
		return false
	if data.route not in ["road","tower","elite","house"] or data.options.size()>4 or data.room_id< -1 or data.room_id>=C.HOUSES.size():
		return false
	if data.lights.size()>3 or data.rooms.size()>2 or data.rewards.size()>4 or data.history.size()>Plan.LENGTH[data.story]:
		return false
	for light in data.lights:
		if not light is int or light not in C.STATIONS or data.lights.count(light)>1:
			return false
	for id in data.rooms:
		if not id is int or id<0 or id>=C.HOUSES.size():
			return false
	for kind in data.rewards:
		if kind not in REWARDS:
			return false
	for row in data.history:
		if not row is Dictionary or not row.get("cards") is Array or not row.get("name") is String or not row.get("task") is String:
			return false
		if not row.get("hp") is int or not row.get("maximum") is int or row.hp<0 or row.hp>row.maximum:
			return false
		if not row.get("seconds") is float or not is_finite(row.seconds) or row.seconds<0 or not row.get("damage") is int or row.damage<0:
			return false
		if row.get("supply") not in Kit.SUPPLIES+[""] or row.cards.size()>4 or not row.cards.all(func(card):return card is String):
			return false
		if not row.get("extra") is bool or row.get("path") not in ["road","tower","elite","house","boss"] or not row.get("zone") is int or row.zone<0 or row.zone>=C.ZONES.size():
			return false
	if data.phase in ["draft","swap","fork","box","house","boss","station"] and data.options.is_empty():
		return false
	return true

func _restore_plan(_data: Dictionary) -> bool:
	plan=Plan.new(story,stage,seed_value,station,route)
	return phase not in ["walk","arrival"]

func restore(data: Dictionary) -> bool:
	for key in SAVED:
		if not data.has(key) or typeof(data[key])!=typeof(get(key)):
			return false
	if data.story<0 or data.story>=Plan.LENGTH.size() or data.stage<1 or data.stage>Plan.LENGTH[data.story] or data.phase not in PHASES:
		return false
	var build = data.get("build")
	if not build is Dictionary or not build.get("hero") is int or build.hero<0 or build.hero>3 or not build.get("weapon") is int:
		return false
	if not _valid_state(data):
		return false
	kit=Kit.new(build.hero,build.weapon%2==1)
	if not kit.restore(build):
		return false
	if not data.checkpoint.is_empty():
		var backup := Kit.new(build.hero,build.weapon%2==1)
		if not data.checkpoint.get("build") is Dictionary or not Progress.flags_ok(data.checkpoint.get("flags")) or not backup.restore(data.checkpoint.build):
			return false
	for key in SAVED:
		set(key,data[key])
	battle=null
	room=null
	if phase=="station":
		plan=null
		return story==4 and stage in [2,3] and options==C.STATIONS.filter(func(id):return id not in lights)
	if story==4 and stage in [2,3,4] and station not in C.STATIONS:
		return false
	if not _restore_plan(data):
		return false
	if route=="house" and plan.side<0:
		return false
	if room_id>=0:
		if phase not in ["inside","house","swap"]:
			return false
		room=Room.new(room_id,data.has("tale") and room_id in Indoor.TREASURE)
	if data.has("battle"):
		if not data.battle is Dictionary or not Progress.flags_ok(data.battle.get("hints")):
			return false
		battle=Battle.new(plan,kit,data.battle.hints,true)
		if not Progress.resume(battle,data.battle):
			return false
	match phase:
		"walk": return battle==null and room==null and kit.hp>0
		"arrival": return battle!=null and battle.is_cleared and plan.is_boss
		"draft":
			if rewards.is_empty() or rewards[0] not in REWARDS or history.is_empty():
				return false
			return options==kit.draft(plan,rewards[0],redrawn)
		"fight": return battle!=null and kit.hp>0 and not checkpoint.is_empty()
		"box":
			var contents := ["苹果"] if plan.is_tower else Plan.shuffled(Kit.SUPPLIES,plan.rng("contents")).slice(0,2)
			return battle!=null and near_box() and options==contents
		"inside","house":
			return room!=null and room.free_at(position_inside) and (phase=="inside" or options==Indoor.ACTIONS[room_id])
		"fork": return options==plan.branches(kit.extras)
		"lost": return is_family and battle!=null and not checkpoint.is_empty() and kit.hp==0
		"boss": return plan.is_boss and battle==null and options.size()==1
		"intro": return stage==1 and battle==null
		"swap":
			if previous=="draft":
				return not rewards.is_empty() and not history.is_empty() and kit.relics.size()==3 and options==kit.relics+["保留原物"] and swap_item in kit.draft(plan,rewards[0],redrawn)
			if previous=="house" and room==null or previous=="box" and battle==null:
				return false
			return previous in ["house","box"] and swap_item in Kit.SUPPLIES.slice(1) and options==["换成"+swap_item,"保留"+kit.pocket]
	return false


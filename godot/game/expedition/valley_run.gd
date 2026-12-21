extends "res://game/expedition/run.gd"

const Road := preload("res://game/expedition/itinerary.gd")
const Tale := preload("res://game/expedition/tale.gd")
const Interlude := preload("res://game/expedition/interlude.gd")
const Actor := preload("res://game/actor.gd")
const Town := Plan.Stories.Town
const Field := Battle.Field
const REACH := 235.0
const Camps := preload("res://game/expedition/world_combat.gd")
var camps := []
var cleared := []
var camp := -1
var prize := ""
var pending_cards := []
var treasures := []
var replacement := ""
var star_origin := Vector2.ZERO
var star_time := 0.0
var recovery := 0.0
var dash_left := 0.0
var dash_cd := 0.0
var dash_axis := Vector2.ZERO
const Errands := preload("res://game/expedition/errands.gd")
var chores := []
var repaired := []
var discovered := []
var known_boxes := []
var box_count := -1
var busy := -1
var work_left := 0.0
var thanked := -1
const WALK_SAVE := ["busy","work_left","repaired","discovered","camp","cleared","prize","pending_cards","treasures","replacement","recovery","dash_left","dash_axis","dash_cd","stop","outside","visited","opened","caches","is_auto","is_latch_open","is_cart_moved",
	"draft_at","card_sets","companion","last_stop","last_message","scene_time","finish_time","picked"]
var town: Town
var tale: Tale
var walker: Actor
var sites := []
var stop := 0
var outside := Vector2.ZERO
var visited := []
var opened := []
var caches := []
var is_auto := true
var is_latch_open := false
var is_cart_moved := false
var draft_at := -1
var card_sets := []
var companion := Vector2.ZERO
var last_stop := Vector2.ZERO
var last_message := ""
var scene_time := 0.0
var finish_time := 0.0
var picked := ""
var trail := PackedVector2Array()
var notice := ""
var notice_time := 0.0
var lit_at := {}
var is_following := false
var travel_speed := 0.0
var is_visiting := false
var is_walking_to_site := false
var is_in_transit := false
var door_time := 0.0
var turn := Vector2.INF
var blocked_time := 0.0
var hand_motion := {}
var apple_guests := PackedVector2Array()
var together := 0.0
var scene: Interlude
var scene_sound := ""
var scene_seconds := 0.0
var gain_left := 0.0

func is_showing() -> bool:
	return scene!=null

func _play_scene() -> void:
	var id := Interlude.expected(self)
	if id=="":
		return
	scene=Interlude.new(id)
	voice=scene.voice()
	notice_time=0
	scene_time=0
	is_dirty=true

func skip_scene() -> void:
	if not scene or scene.age<0.75:
		return
	if scene.id=="ride":
		outside=point()
		walker.pos=outside
		walker.is_walking=false
		turn=Vector2.INF
		blocked_time=0
		dash_left=0
		trail.clear()
		scene_time=0
		announce("到乐园啦！请电工合上总闸。")
	else:
		scene_seconds+=minf(scene.age,scene.shot.seconds)
	scene=null
	scene_sound=""
	door_time=0.32
	if phase=="arrival":
		_enter("won")
	elif phase=="inside" and room_id==17 and tale.step==2:
		announce("轮到你了。回到柜台，给自己的车票盖章。",3.2)
	is_dirty=true

func clock() -> float:
	return elapsed+scene_seconds+(scene.age if scene and scene.id!="ride" else 0.0)

func growth_line() -> String:
	if not tale or gain_left<=0:
		return ""
	if history.is_empty():
		if tale.past.is_empty():
			return ""
		var before: Dictionary=tale.past[-1]
		return "带上 %s %d 级　%s"%[before.skill,before.get("rank",1),before.gift]
	var gifts: Array=history[-1].cards
	if gifts.is_empty():
		return ""
	var level := kit.rank(gifts[0])
	var label: String=gifts[0]+(" %d 级"%level if level>0 else "")
	return "获得 "+label+(" · "+gifts[1] if gifts.size()>1 else "")

func _init(id := 0, hero := 0, family := true, number := 1, map: Town=null) -> void:
	super(id,hero,false,family,number)
	town=map if map else Town.new()
	_walker()

func _walker() -> void:
	var info: Dictionary=C.HEROES[kit.hero_id]
	walker=Actor.new(info.id,outside,kit.maximum(),kit.speed(),0,C.HERO_HEIGHT[kit.hero_id]*1.42)

func begin_chapter(series: bool, past := []) -> void:
	tale=Tale.new(series)
	tale.past=past.duplicate(true)
	camps=Camps.sites(town,story,seed_value)
	if not past.is_empty():
		cleared=past[-1].get("cleared",[]).duplicate()
	if not past.is_empty():
		var previous_chapter: Dictionary=past[-1]
		outside=previous_chapter.at
		kit=Kit.new(kit.hero_id,previous_chapter.build.weapon%2==1)
		kit.restore(previous_chapter.build.duplicate(true))
		visited=previous_chapter.get("visited",[]).duplicate()
		opened=previous_chapter.get("opened",[]).duplicate()
		treasures=previous_chapter.get("treasures",[]).duplicate()
		caches=previous_chapter.get("boxes",[]).duplicate(true)
		repaired=previous_chapter.get("repaired",[]).duplicate()
		discovered=previous_chapter.get("discovered",[]).duplicate()
		is_cart_moved=previous_chapter.get("cart",false)
		is_latch_open=previous_chapter.get("latch",false)
		if not kit.owns(previous_chapter.gift) and kit.relics.size()<5 and previous_chapter.gift not in kit.spent:
			kit.grant(previous_chapter.gift)
	if story>=2 or story>=1 and kit.star_level>=4:
		kit.unlock()
	choose(0)

func announce(line: String, seconds := 2.6) -> void:
	notice=line
	notice_time=seconds

func active_site() -> Dictionary:
	return sites[stop]

func point() -> Vector2:
	return plan.center

func destination() -> Vector2:
	if tale and not tale.points.is_empty():
		return tale.points[tale.trail_step(plan.activity)]
	return point()

func can_help() -> bool:
	if scene or not tale or phase!="walk" or tale.points.is_empty() or not card_sets.is_empty():
		return false
	var at := destination()
	return Field.area_distance(outside,at)<131 and town.can_see(outside,at,Town.BODY)

func help_action() -> String:
	if plan.activity=="wash":
		return Tale.TRAILS.wash[tale.trail_step("wash")]
	if plan.activity=="cross":
		var who := "奶奶" if tale.companion==0 else "弟弟"
		return ["牵好"+who,"一起往前走","送大家到东岸"][tale.step]
	return Tale.ACTIONS[plan.activity]

func _help() -> void:
	if door_time>0 or not can_help():
		return
	if plan.activity=="cross" and tale.step==1 and together<0.85:
		announce("在脚印旁停一停，等家人走过来。",0.8)
		return
	var at := destination()
	hand_motion={"action":plan.activity,"from":at,"to":outside,"start":elapsed}
	if plan.activity=="rally":
		flags.erase("rally")
		_find_stops()
		mark(0)
		door_time=0.35
		announce("乡亲们看见旗子了！咱们先到红瓦街清路。",3.6)
		return
	if plan.activity=="paper":
		hand_motion.to=point()+Vector2(98,-145)
	elif plan.activity=="wash":
		hand_motion.from=outside
		hand_motion.to=at
	if tale.trail_step(plan.activity)+1==tale.points.size():
		_finish_stage()
		return
	tale.step+=1
	turn=Vector2.INF
	scene_time=0
	if plan.activity=="cross":
		announce("一起走到桥中间，停一停。" if tale.step==1 else "奶奶跟上了！牵好手，走到对岸。",2.4)
	elif plan.activity=="wash":
		announce("奶奶接过苹果。弟弟在另一边等你呢！")
	else:
		announce(["收好了！再找一找下一件。","还剩最后一件。"][tale.step-1],1.4)
	door_time=0.35
	is_dirty=true

func is_working() -> bool:
	return tale!=null and tale.is_playing and phase in ["walk","inside"]

func work_kind() -> String:
	return "clock" if phase=="inside" else plan.activity

func work_line() -> String:
	var line: String=Tale.WORK[work_kind()].lines[tale.step]
	if plan.activity=="care" or plan.is_station:
		return tale.partner(kit.hero_id,station)+"说，"+line
	return line

func answer(index: int) -> void:
	if not is_working() or door_time>0:
		return
	var work: Dictionary=Tale.WORK[work_kind()]
	if index not in range(work.buttons.size()):
		return
	var desired: int=work.sequence[tale.step]
	if desired>=0 and desired!=index:
		announce(work.hints[tale.step])
		return
	match plan.activity:
		"care": tale.companion=index
		"paint": tale.colors.append(index)
		"rail": flags.rail=maxi(0,tale.companion)
	notice_time=0
	tale.step+=1
	is_dirty=true
	door_time=0.26
	if tale.step==work.sequence.size():
		if work_kind()=="clock":
			_complete_job()
		elif plan.activity=="wash":
			tale.is_playing=false
			tale.prepare(town,active_site())
			announce("小手洗干净啦！先把苹果递给奶奶。")
		else:
			_finish_stage()

func focus() -> Vector2:
	return battle.hero.pos if battle else outside

func is_escorting() -> bool:
	return (story==0 and stage in [4,5]) or (story==2 and (stage in [3,4] or tale and stage==5)) or (tale and story==4 and stage==7)

func _gates() -> void:
	Tale.bounds_for(town,Tale.region(story) if tale else town.bounds,story if tale else -1)
	town.set_gate("cart",Rect2(town.movable.cart-Vector2(90,58),Vector2(180,58)),not is_cart_moved)
	town.set_gate("latch",Rect2(town.movable.latch-Vector2(73,23),Vector2(146,26)),not is_latch_open)
	if tale and chores.is_empty():
		chores=Errands.places(town,story)
	town.set_gate("garden",Rect2(town.movable.garden-Vector2(70,46),Vector2(140,45)),2 not in visited)

func _find_stops() -> void:
	if tale:
		sites=tale.sites(town,story,stage,seed_value,lights,flags,kit.extras)
		return
	sites=Road.sites(town,story,stage,seed_value,lights,flags,kit.extras)

func mark(index: int) -> void:
	if scene or index not in range(sites.size()):
		return
	if tale and tale.step>0 and index!=stop:
		announce("先把手里的事做完吧。")
		return
	stop=index
	turn=Vector2.INF
	blocked_time=0
	var site := active_site()
	station=site.station
	route=site.route
	plan=Plan.new(story,stage,seed_value,station,route)
	plan.locate(town,site,is_family)
	if tale:
		tale.is_playing=false
		tale.prepare(town,site)
		apple_guests.clear()
		if story==0 and stage==5 and not history.is_empty() and history[-1].site.action=="wash":
			apple_guests=tale.apple_spots(town,history[-1].site.at)
	is_dirty=true

func _start_stage() -> void:
	battle=null
	checkpoint={}
	room_id=-1
	room=null
	is_visited=false
	_gates()
	_find_stops()
	var first := 0
	if tale and story==4 and stage in [2,3,4]:
		var route_plan := station_route()
		if not route_plan.is_empty():
			first=route_plan[0].index
	mark(first)
	gain_left=3.6
	if stage==1:
		if not tale or tale.past.is_empty():
			outside=Road.start(town,active_site(),story)
		last_message=Tale.CHAPTERS[story][0][5] if tale else Road.WELCOME[story]
		scene_time=4.8
		last_stop=outside+Vector2(-137,4)
		voice="" if tale else "story"+str(story)
	walker.pos=outside
	walker.is_walking=false
	_enter("walk")
	door_time=0.5
	if is_escorting() and (companion==Vector2.ZERO or companion.distance_to(outside)>310):
		companion=town.safe(outside+Vector2(-85,30))
	elif not is_escorting():
		companion=Vector2.ZERO

func _begin_fight(index: int) -> void:
	mark(index)
	if is_family and plan.is_boss:
		kit.heal(maxi(0,ceili(kit.maximum()*0.70)-kit.hp))
	_battle()
	battle.hero.pos=outside
	battle.hero.origin=battle.hero.pos
	battle.hero.face=walker.face
	battle.hero.stride=walker.stride
	checkpoint.entry=battle.hero.pos
	_welcome()

func _welcome() -> void:
	var line: String=Tale.CHAPTERS[story][stage-1][5] if tale else Road.ARRIVAL[story][stage-1]
	if plan.activity=="challenge":
		voice=""
		battle.message("守住哨塔，打完就回到原来的任务。" if plan.is_tower else "赶走精英追兵，赢一件额外的遗物。",3.5)
		return
	if is_escorting() and not plan.is_boss:
		# 同伴在入口附近等候。狭窄处沿同一段街道找空位，不让人或果车卡进桥栏。
		var foot := companion
		var f := battle.field
		if not f.free_at(foot) or Field.area_distance(foot,battle.hero.pos)>237 or not f.can_see(foot,battle.hero.pos):
			foot=f._spot(battle.hero.pos-Vector2(94,23),[f.post,f.lever,f.chest,f.goal])
		battle.escort=foot
		companion=foot
		line="靠近果车，每次少受 2 点伤害。" if story==0 else "跟着奶奶和弟弟走，站在一起少受 2 点伤害。"
	elif not battle.field.apples.is_empty():
		line="踩到苹果就能装筐，还能加护盾！"
	elif story==1 and stage<=3:
		line="边打边捡零件，大招冷却能少两秒！"
	if plan.is_tower:
		line="进光圈守住哨塔，给乡亲争取时间！"
	elif plan.is_station:
		line={4:"推草捆撞开追兵，接通风车！",5:"敲钟震开追兵，接通钟楼！",7:"扳动闸门，用水冲开木盾！"}[station]
	if plan.is_boss:
		voice="leader"+str(story) if story<4 else "boss"
		if tale and story==1:
			# 原配音让孩子踩钟，与第三拍等红圈的规则不符。
			voice=""
	elif stage==1 and story!=4:
		voice=""
	battle.message(line,3.5)
	scene_time=0
	notice_time=0
	is_following=false

func retry() -> void:
	if phase!="lost" or not is_family:
		return
	super.retry()
	battle.hero.pos=checkpoint.entry
	battle.hero.origin=battle.hero.pos
	_welcome()
	voice="back"

# 先用实际的电箱位置计算各段路网距离。最后一站可搭车，不把回程算进步行距离。
func station_route(first := -1) -> Array:
	if not tale or story!=4 or stage not in [2,3,4]:
		return []
	var stops := [sites]
	for future in range(stage+1,5):
		stops.append(tale.sites(town,story,future,seed_value,lights,flags,kit.extras))
	var cache := {}
	var best := {"length":INF,"legs":[]}
	_compare_routes(outside,stops,first,[],0.0,cache,best)
	return best.legs

func _compare_routes(from: Vector2, stops: Array, first: int, legs: Array, total: float, cache: Dictionary, best: Dictionary) -> void:
	if legs.size()==stops.size():
		best.length=total
		best.legs=legs
		return
	var choices: Array=stops[legs.size()]
	for i in choices.size():
		var site: Dictionary=choices[i]
		if legs.is_empty() and first>=0 and i!=first or legs.any(func(leg):return leg.station==site.station):
			continue
		var key := Vector4(from.x,from.y,site.at.x,site.at.y)
		if not cache.has(key):
			var path := town.path(from,site.at)
			var distance := 0.0
			var last := from
			for p in path:
				distance+=Field.area_distance(last,p)
				last=p
			cache[key]={"station":site.station,"index":i,"path":path,"length":distance}
		var leg: Dictionary=cache[key]
		if not leg.path.is_empty() and total+leg.length<best.length:
			_compare_routes(site.at,stops,first,legs+[leg],total+leg.length,cache,best)

func can_ride() -> bool:
	return tale!=null and phase=="walk" and story==4 and stage==5 and lights.size()==3 and plan.activity=="power" and not scene and not is_working() and busy<0 and card_sets.is_empty() and history.size()==4 and outside.distance_to(history[-1].site.at)<235 and town.can_see(outside,history[-1].site.at)

func select_near_station() -> bool:
	if not tale or phase!="walk" or not plan.is_station or not card_sets.is_empty() or scene or tale.is_playing or tale.step!=0:
		return false
	for i in sites.size():
		var site: Dictionary=sites[i]
		if site.route=="road" and Field.area_distance(outside,site.at)<150 and town.can_see(outside,site.at,Town.BODY):
			if i!=stop:
				mark(i)
			return true
	return false

func _engage(index: int) -> void:
	camp=index
	plan=Camps.encounter(town,camps[index],seed_value,is_family)
	_battle()
	battle.hero.pos=outside
	battle.hero.origin=outside
	battle.hero.face=walker.face
	checkpoint.entry=outside
	if plan.is_tower:
		battle.spawn_wave(2)
	else:
		battle.spawn_wave(0)
	is_following=false
	notice_time=0
	scene_time=0

func _leave_camp(success: bool) -> void:
	var site: Dictionary=camps[camp]
	outside=battle.hero.pos
	walker.pos=outside
	walker.face=battle.hero.face
	if success:
		kills+=battle.kills
		cleared.append(site.id)
		battle.eat(15)
		if site.kind=="tower":
			for group in camps:
				if group.kind=="pack" and group.at.distance_to(site.at)<1150 and group.id not in cleared:
					cleared.append(group.id)
		if site.kind=="elite":
			pending_cards.append("relic")
		gain_starlight(3 if site.kind=="tower" else 1,outside)
		announce("哨塔亮起来了！" if site.kind=="tower" else "小路安全了！")
	elif site.kind=="tower":
		announce("哨塔没守住，随时可以再试。")
	camp=-1
	battle=null
	checkpoint={}
	finish_time=0
	door_time=0.25
	_enter("walk")
	mark(stop)
	_show_cards()

func _detect() -> void:
	if not card_sets.is_empty() or door_time>0 or is_visiting and not tale:
		return
	if tale:
		# 徒步到任意一座尚未送电的电站都能合闸。带路时保留所选目标。
		if route=="road" and not is_walking_to_site and select_near_station():
			return
		var goal := destination()
		var distance := Field.area_distance(outside,goal)
		if tale.is_playing:
			if distance>205:
				tale.is_playing=false
				is_dirty=true
			return
		if distance>REACH:
			for i in camps.size():
				var site: Dictionary=camps[i]
				if site.kind!="tower" and site.id not in cleared and outside.distance_to(site.at)<=360 and town.can_see(outside,site.at):
					_engage(i)
					return
		if is_visiting or plan.room>=0 or distance>REACH or not town.can_see(outside,goal,Town.BODY):
			return
		if plan.activity in ["fight","boss","challenge"]:
			_begin_fight(stop)
		elif plan.activity in Tale.WORK and tale.points.is_empty() and distance<150:
			tale.is_playing=true
			door_time=0.12
			notice_time=0
			scene_time=0
			is_dirty=true
		return
	for i in sites.size():
		if is_walking_to_site and i!=stop:
			continue
		var site: Dictionary=sites[i]
		var p: Vector2=site.at
		if site.room>=0 or Field.area_distance(outside,p)>REACH or not town.can_see(outside,p,Town.BODY):
			continue
		_begin_fight(i)
		return

func _escort() -> void:
	if not is_escorting():
		return
	if trail.is_empty() or trail[-1].distance_to(outside)>14:
		trail.append(outside)
	while trail.size()>1 and (trail.size()>11 or outside.distance_to(companion)>154):
		companion=trail[0]
		trail.remove_at(0)

func on_family_bridge() -> bool:
	if not tale or not plan or plan.activity!="cross":
		return false
	var bridge: Array=C.BRIDGES[plan.bridge]
	return absf(outside.y-bridge[1]*C.SCALE.y)<365 and absf(outside.x-bridge[0]*C.SCALE.x)<bridge[2]*C.SCALE.x*0.5+160

func world_speed(sprint: bool) -> float:
	var speed := maxf(travel_speed,kit.speed()*(1.85 if sprint else 1.45))
	return minf(420,speed) if on_family_bridge() else speed

# 罗盘平时只指大方向。持续往任务方向撞墙时才求一次绕行路线。
func _check_turn(before: Vector2, move: Vector2, dt: float) -> void:
	if not tale or is_following or is_visiting or is_working() or not card_sets.is_empty():
		turn=Vector2.INF
		blocked_time=0
		return
	if turn.is_finite() and (outside.distance_to(turn)<46 or outside.distance_to(turn)>620 or town.can_see(outside,destination(),Town.BODY) or not town.can_see(outside,turn,Town.BODY)):
		turn=Vector2.INF
	if move.dot(destination()-outside)<=0 or outside.distance_squared_to(before)>0.25:
		blocked_time=0
		return
	blocked_time+=dt
	if blocked_time>=0.32 and blocked_time-dt<0.32 and not town.can_see(outside,destination(),Town.BODY):
		var path := town.path(outside,destination())
		var corner := town.ahead(outside,path,8)
		if corner.distance_to(outside)>46:
			turn=corner

func _enter_house(id: int, side: bool) -> void:
	if not card_sets.is_empty():
		announce("先挑一份本领，再进屋吧。")
		return
	room_id=id
	if tale:
		tale.is_playing=false
	room=Room.new(id,tale!=null and id in Indoor.TREASURE)
	position_inside=room.side if side else room.front
	door_time=0.42
	_enter("inside")
	notice_time=0
	scene_time=0
	is_following=false
	# 旧旁白中的苹果汁和把手等物品已经换屋，只有内容相符才播放。
	voice="home"+str(id) if (id in [0,2,5,7,9,10,12,13,15,16] or not tale and id==17 and plan.room==17) and id not in visited else ""

func _exit_house(side: bool) -> void:
	if tale:
		tale.is_playing=false
	var id := room_id
	var door := town.back_doors[id] if side else C.door(id)
	outside=door if town.free_at(door) else town.safe(door)
	walker.pos=outside
	walker.face=Vector2.DOWN
	walker.is_walking=false
	door_time=0.55
	trail.clear()
	if is_escorting():
		companion=outside
	room_id=-1
	room=null
	if id==plan.room and not has_errand(id):
		_finish_stage()
	else:
		_enter("walk")
	_show_cards()

# 先到任务屋能看到告示，故事走到这里时再办正事。
func early_visit(id: int) -> bool:
	if id==17:
		return plan.room!=17
	if not tale or id not in Tale.EARLY_VISITS:
		return false
	var visit: Array=Tale.EARLY_VISITS[id]
	return story==visit[0] and stage<visit[1]

func has_errand(id: int) -> bool:
	if id==17 and plan.room==17:
		return not flags.get("ticket",false)
	if tale and id==plan.room:
		if id==1:
			return not flags.has("lane")
		if id==6:
			return not flags.get("pendulum",false)
	return id not in visited

func house_item(id: int) -> String:
	if tale and id==plan.room and id==17:
		return ["奶奶和弟弟","等候脚印","我的车票"][tale.step]
	if tale and id==plan.room and id==6:
		return "钟表师傅"
	return Tale.EARLY_VISITS[id][2] if early_visit(id) else Indoor.ITEMS[id]

func has_story_job() -> bool:
	return tale!=null and room_id>=0 and room_id==plan.room and has_errand(room_id)

func is_making_way() -> bool:
	return has_story_job() and room_id==17 and tale.step==1

func inside_goal() -> Vector2:
	if is_making_way():
		return room.loot+Vector2(176,58)
	return room.loot

func can_interact_inside() -> bool:
	return not is_making_way() and super.can_interact_inside()

func _complete_job() -> void:
	tale.step=0
	tale.is_playing=false
	Indoor.use(room_id,0,kit,flags)
	_next_room()
	_play_scene()

func house_action() -> String:
	if early_visit(room_id):
		return "看"+house_item(room_id)
	if has_story_job():
		if room_id==17:
			return ["请祖孙先走","站到右边脚印上","给自己的票盖章"][tale.step]
		return "取推车把手" if room_id==1 else "和师傅一起修钟"
	return "拿"+Indoor.ITEMS[room_id]

func _next_room() -> void:
	if room_id not in visited:
		visited.append(room_id)
	if tale and not early_visit(room_id) and room_id not in kit.homes:
		var before := kit.maximum()
		kit.homes.append(room_id)
		kit.heal(kit.maximum()-before)
		if room_id in Indoor.REST:
			kit.heal(kit.maximum())
			if kit.pocket=="":
				kit.store("糯米饭")
			if kit.reserve=="":
				kit.store("薄荷水")
		gain_starlight(2,outside)
	_gates()
	_enter("inside")
	if early_visit(room_id):
		announce(Tale.EARLY_VISITS[room_id][3],4.0)
	elif tale and room_id==17:
		announce("车票盖好章了。奶奶和弟弟在车上等我们！",4.0)
	elif room_id==6:
		announce("钟摆装好了！下一场首次大招冷却少两秒。")
	elif room_id==2:
		announce("拿到钥匙，庄园的近路开了！")
	else:
		announce(house_item(room_id)+"拿好了，去门口吧。")
	if tale and room_id in kit.homes:
		var changes := {3:"生命上限加 8",4:"脚步快了 4%",7:"大招快了 0.4 秒",10:"普攻加强 5%",15:"护盾上限加 5"}
		if room_id in changes:
			announce(changes[room_id]+"，以后一直有效。")
		elif room_id in Indoor.REST:
			announce("歇好啦！生命和口袋都补满了。")
		elif room_id in Indoor.TREASURE and room_id not in opened:
			announce("屋里还藏着一个金边成长箱。")
	door_time=0.2

func nearby() -> Dictionary:
	if phase=="inside":
		if has_errand(room_id) and can_interact_inside():
			return {"id":"house","text":house_action()}
		if room.chest.is_finite() and room_id not in opened and room.chest.distance_to(position_inside)<102 and room.can_see(position_inside,room.chest):
			return {"id":"inside_box","text":"开成长箱" if tale and room_id in Indoor.TREASURE else "开红箱"}
		if position_inside.distance_to(room.front)<(55 if is_making_way() else 115):
			return {"id":"front","text":"出门"}
		if position_inside.distance_to(room.side)<116:
			return {"id":"side","text":"走侧门"}
		return {}
	if phase!="walk" or busy>=0:
		return {}
	if can_help():
		return {"id":"help","text":help_action()}
	if can_ride():
		return {"id":"ride","text":"搭车回乐园"}
	for i in camps.size():
		var site: Dictionary=camps[i]
		if site.kind=="tower" and site.id not in cleared and outside.distance_to(site.at)<128 and town.can_see(outside,site.at):
			return {"id":"tower","index":i,"text":"敲钟守塔"}
	for box in growth_boxes():
		if box.id not in treasures and outside.distance_to(box.at)<128 and town.can_see(outside,box.at):
			return {"id":"treasure","text":"开成长箱","box":box}
	for i in caches.size():
		if caches[i].at.distance_to(outside)<122 and not caches[i].open and town.can_see(outside,caches[i].at):
			return {"id":"chest","index":i,"text":supply_label(caches[i].key)}
	for i in C.HOUSES.size():
		if outside.distance_to(C.door(i))<112 or outside.distance_to(town.back_doors[i])<87:
			return {"id":"door","index":i,"text":"进"+C.HOUSES[i][0]}
	if tale:
		for job in chores:
			if not job.open or outside.distance_to(job.at)>135 or not town.can_see(outside,job.at):
				continue
			if job.index in repaired:
				if job.name=="水泵" and kit.hp<kit.maximum():
					return {"id":"drink","text":"喝水恢复生命"}
				continue
			if job.guard!="" and job.guard not in cleared:
				return {"id":"guard","text":"先赶走泥怪"}
			return {"id":"errand","text":job.kind+job.name,"index":job.index}
		return {}
	for key in ["latch","cart"]:
		if key in town.gates and outside.distance_to(town.movable[key])<140:
			return {"id":key,"text":"打开便道" if key=="latch" else "移开推车"}
	return {}

func supply_label(key: String) -> String:
	if key!="苹果" and kit.pocket!="" and (not tale or kit.reserve!=""):
		return "用"+kit.pocket+"换"+key
	return "收下"+key

func _supply(key: String, during: bool) -> void:
	if key=="苹果":
		if during and not battle.is_cleared:
			battle.eat(15)
		elif kit.hp>=kit.maximum():
			if tale:
				kit.protect(5)
			else:
				flags.shield=mini(25,flags.get("shield",0)+5)
		else:
			kit.heal(15+[0,4,7][kit.rank("药囊")])
	else:
		if tale and kit.reserve=="":
			kit.store(key)
		else:
			kit.pocket=key
	picked=key
	announce("拿到了"+key,1.65)
	if during:
		battle.is_box_open=true
		battle.supply=key
		battle.message(notice,1.65)
	is_dirty=true

func loot() -> String:
	if plan.is_tower:
		return "苹果"
	return Plan.shuffled(Kit.SUPPLIES,plan.rng("contents"))[0]

func interact() -> void:
	if scene:
		return
	if phase=="inside" and door_time>0 and nearby().get("id","") in ["front","side"]:
		return
	if phase=="fight":
		if battle.dodge>0:
			return
		if near_box():
			_supply(loot(),true)
		elif near_machine() and not battle.is_cleared:
			battle.use_machine()
		elif battle.is_cleared:
			exit_field()
		return
	var action := nearby()
	match action.get("id",""):
		"ride":
			scene=Interlude.new("ride")
			notice_time=0
			is_dirty=true
		"errand":
			busy=action.index
			work_left=1.2
			is_dirty=true
		"drink":
			kit.heal(kit.maximum())
			announce("喝了清凉的水，生命恢复啦。")
			is_dirty=true
		"treasure": _treasure(action.box.id,action.box.relic)
		"tower": _engage(action.index)
		"help": _help()
		"door": _enter_house(action.index,outside.distance_to(town.back_doors[action.index])<87)
		"house":
			if early_visit(room_id):
				_next_room()
			elif has_story_job() and room_id in [6,17]:
				if door_time>0:
					return
				if room_id==6:
					tale.is_playing=true
					notice_time=0
					door_time=0.2
				elif tale.step==0:
					tale.step=1
					announce("请奶奶和弟弟先走。往右走到脚印上，给他们让路。",4)
				else:
					_complete_job()
				is_dirty=true
			elif Indoor.ACTIONS[room_id].size()==1:
				Indoor.use(room_id,0,kit,flags)
				_next_room()
			else:
				_enter("house",Indoor.ACTIONS[room_id])
		"inside_box":
			opened.append(room_id)
			if tale and room_id in Indoor.TREASURE:
				_treasure("room"+str(room_id),room_id%2==0)
			else:
				_supply("苹果",false)
		"front","side": _exit_house(action.id=="side")
		"chest":
			caches[action.index].open=true
			_supply(caches[action.index].key,false)
			var idx: int=caches[action.index].stage-1
			if idx in range(history.size()):
				history[idx].supply=picked
		"latch","cart":
			if action.id=="cart":
				is_cart_moved=true
			else:
				is_latch_open=true
			_gates()
			announce("便道打开啦！")
			is_dirty=true

func _finish_errand() -> void:
	var job: Dictionary=chores[busy]
	repaired.append(busy)
	if busy in [23,24]:
		is_cart_moved=23 in repaired
		is_latch_open=24 in repaired
		_gates()
	if job.kind=="帮忙":
		thanked=busy
		var reward: String=Kit.SUPPLIES[plan.rng("neighbor"+str(busy)).randi_range(0,Kit.SUPPLIES.size()-1)]
		if kit.reserve!="" and kit.pocket!="":
			reward="苹果"
		_supply(reward,false)
		announce("谢谢你！送你"+reward+"，星光 +2")
	else:
		announce(job.name+"收拾好啦！星光 +1" if busy<13 else job.name+"修好啦！星光 +2")
	busy=-1
	work_left=0.0
	gain_starlight(1 if job.index<13 else 2,job.at)

func growth_boxes() -> Array:
	if not tale:
		return []
	if box_count==cleared.size():
		return known_boxes
	box_count=cleared.size()
	var result := [{"id":"lane","at":town.ground(C.world(322,555)),"relic":false}]
	for site in camps:
		if site.kind=="tower" and site.id in cleared:
			result.append({"id":site.id,"at":town.ground(site.at+Vector2(104,56)),"relic":int(site.id.right(1))%2==0})
	known_boxes=result
	return result

func _treasure(id: String, relic: bool) -> void:
	treasures.append(id)
	if story>=1 and kit.unlocked_weapons.size()==1:
		kit.unlock()
		announce("拿到"+Kit.WEAPONS[kit.hero_id*2+1]+"，按 Tab 换武器。")
	elif story>=1 and kit.upgrade=="":
		pending_cards.append("forge")
	elif story>=3 and not kit.enhanced:
		kit.enhanced=true
		announce("武器又升了一级！")
	else:
		pending_cards.append("relic" if relic else "skill")
	gain_starlight(2,outside)
	_show_cards()

func switch_weapon() -> void:
	if kit.unlocked_weapons.size()!=2 or phase not in ["walk","fight","inside"]:
		return
	kit.weapon=kit.weapon^1
	if battle:
		checkpoint.build.weapon=kit.weapon
		battle.shots.clear()
		battle.combo=0
	announce("换上"+Kit.WEAPONS[kit.weapon])
	is_dirty=true

func gain_starlight(amount: int, source_pos: Vector2) -> void:
	star_origin=source_pos
	star_time=0.72
	kit.starlight+=amount
	while kit.starlight>=kit.star_next():
		kit.starlight-=kit.star_next()
		kit.star_level+=1
		kit.mastery=mini(10,kit.star_level)
		pending_cards.append("skill")
	if story>=1 and kit.star_level>=4:
		kit.unlock()
	is_dirty=true
	_show_cards()

func is_forging() -> bool:
	return prize=="forge"

func _story_rewards() -> void:
	if stage==3 and story>=1 and kit.upgrade=="":
		pending_cards.append("forge")
	if story>=3 and stage==3 and kit.upgrade!="":
		kit.enhanced=true
	gain_starlight(4 if stage==1 else 3,outside)

func _choices(kind: String) -> Array:
	var keys := kit.eligible(Kit.SKILLS[kit.hero_id]+Kit.OFFENSE+Kit.DEFENSE)
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value+kit.star_level*113+story*17+int(kit.is_rerolled)*239+treasures.size()*11
	if kind=="forge":
		keys=Kit.FORGE.duplicate()
	elif kind=="relic":
		keys=Plan.shuffled(kit.eligible(Kit.RELICS),rng).slice(0,2)
	elif kind=="replace":
		keys=kit.relics+["保留原物"]
	else:
		keys=Plan.shuffled(keys,rng).slice(0,3)
	return keys.map(func(item):return [item])

func _show_cards() -> void:
	if not tale or phase!="walk" or not card_sets.is_empty() or scene or is_working():
		return
	while not pending_cards.is_empty():
		prize=pending_cards.pop_front()
		kit.is_rerolled=false
		card_sets=_choices(prize)
		if not card_sets.is_empty():
			return
		prize=""
		kit.heal(15)

# 早期合并版的待选奖励还原时仍需同时列出塔、精英、改造和遗物。
# 先在临时背包中依次检查，避免把同一遗物或已满级的本领发两次。
func _offers(source: Plan, redraw: bool) -> Array:
	if is_forging():
		return Kit.FORGE.map(func(style):return [style])
	var primary := "basic" if source.has_draft() else ""
	var extra := ""
	if history[draft_at].extra:
		extra="elite" if source.is_elite else ["survive","attack","summon"][source.tower]
	if primary=="":
		primary=extra
		extra=""
	if primary=="":
		return []
	var result := []
	var base := kit.draft(source,primary,redraw)
	for i in base.size():
		var copy := Kit.new(kit.hero_id)
		copy.restore(kit.snapshot())
		var group := [base[i]]
		copy.grant(base[i])
		if extra!="":
			var bonus := copy.draft(source,extra,redraw)
			if not bonus.is_empty():
				var card: String=bonus[i%bonus.size()]
				group.append(card)
				copy.grant(card)
		if source.stage==3:
			var gifts := copy.draft(source,"gift")
			group.append(Kit.FORGE[i%2])
			group.append(gifts[(i/2)%gifts.size()])
		result.append(group)
	return result

func _reward_plan() -> Plan:
	var entry: Dictionary=history[draft_at]
	var p := Plan.new(story,draft_at+1,seed_value,entry.station,entry.path)
	p.locate(town,entry.site,is_family)
	return p

func reroll() -> void:
	if prize=="skill" and not kit.is_rerolled:
		kit.is_rerolled=true
		card_sets=_choices(prize)
		is_dirty=true
		return
	if phase!="walk" or kit.is_rerolled or card_sets.is_empty() or draft_at<0 or is_forging():
		return
	var p := _reward_plan()
	if p.is_elite and not p.has_draft():
		return
	kit.is_rerolled=true
	redrawn=true
	card_sets=_offers(p,true)
	is_dirty=true

func choose(index: int) -> void:
	if phase=="walk" and index in range(card_sets.size()):
		if prize!="":
			var chosen: String=card_sets[index][0]
			if prize=="replace":
				if index<5:
					kit.relics[index]=replacement
				replacement=""
			elif chosen in Kit.RELICS and kit.relics.size()==5:
				replacement=chosen
				prize="replace"
				card_sets=_choices(prize)
				is_dirty=true
				return
			else:
				kit.grant(chosen)
				if not history.is_empty() and history[-1].cards.size()<4:
					history[-1].cards.append(chosen)
			prize=""
			card_sets.clear()
			_show_cards()
			is_dirty=true
			return
		var row: Dictionary=history[draft_at]
		var what: Array=card_sets[index]
		for key in what:
			kit.grant(key)
			row.cards.append(key)
		row.hp=kit.hp
		row.maximum=kit.maximum()
		picked=what[0]
		gain_left=2.3
		if not is_forging():
			voice="learn"+str(kit.hero_id)
		if not tale or scene_time<0.8:
			announce("学会了"+"、".join(what),2.2)
		card_sets.clear()
		draft_at=-1
		redrawn=false
		is_dirty=true
		door_time=maxf(door_time,0.18)
		return
	if phase=="house" and index in range(options.size()):
		var supply := Indoor.pocket(room_id,index)
		if tale and supply!="" and kit.reserve=="":
			kit.store(supply)
			_next_room()
			return
		if not _item(supply,"house"):
			return
		Indoor.use(room_id,index,kit,flags)
		_next_room()
		return
	super.choose(index)

func _finish_stage() -> void:
	if camp>=0:
		_leave_camp(not battle.is_failed)
		return
	var site := active_site()
	var is_extra := route=="elite" or (route=="tower" and battle!=null and battle.is_defended)
	if battle:
		trail.clear()
		kills+=battle.kills
		outside=focus()
		walker.pos=outside
		walker.face=battle.hero.face
		walker.stride=battle.hero.stride
		if battle.field.chest!=Vector2.ZERO and not battle.is_failed:
			caches.append({"at":battle.field.chest,"key":loot(),"open":battle.is_box_open,"stage":stage})
			ordinary_since_box=0
		else:
			ordinary_since_box+=1
	if story==0 and stage<=2:
		flags.apples=stage
	if story==4 and stage==1:
		flags.train_key=true
	if tale and story==4 and stage==5:
		flags.rally=true
	if story in [3,4] and stage==5:
		flags.power=true
		lit_at[9]=clock()+(1.0 if tale and story==3 else 0.0)
	var cues: Array=[
		{1:"step01",2:"step02",3:"step03"},{1:"step11",2:"step12",3:"step13"},
		{1:"step21",2:"step22"},{1:"step31",2:"step32",3:"step33",4:"step34"},{1:"key"}
	]
	voice=cues[story].get(stage,"")
	if plan.is_station:
		lights.append(station)
		lit_at[station]=clock()
		voice="all_lit" if lights.size()==3 else {4:"windmill",5:"clock",7:"water"}[station]
	elif story==3 and (stage==2 or stage==3 and not tale):
		lights.append(plan.zone)
		lit_at[plan.zone]=clock()
	history.append({"zone":plan.zone,"path":"boss" if plan.is_boss else route,"name":site.name,
		"hp":kit.hp,"maximum":kit.maximum(),"cards":[],"task":plan.task(),"extra":is_extra,
		"seconds":battle.combat_seconds if battle else 0.0,"damage":battle.total_damage if battle else 0,
		"supply":battle.supply if battle else "","station":station,"site":site.duplicate()})
	last_stop=point()
	if battle and battle.field.goal!=Vector2.ZERO:
		last_stop=battle.field.goal
	last_message=Road.DONE[story][stage-1]
	if tale:
		tale.step=0
		tale.is_playing=false
		last_message=Tale.CHAPTERS[story][stage-1][6]
		if site.action=="care":
			var other := "弟弟" if tale.companion==0 else "奶奶"
			last_message=tale.partner(kit.hero_id,-1)+"陪着"+other+"。一起到西岸，把挡路的泥怪赶走吧。"
		elif plan.is_station:
			last_message=tale.partner(kit.hero_id,station)+"送来回音！"+last_message
		voice=[{3:"step03"},{1:"step11",2:"step12",3:"step13"},{},{},{1:"key"}][story].get(stage,"")
	scene_time=3.6
	notice_time=0
	finish_time=0
	if plan.is_boss:
		_enter("arrival")
		_play_scene()
		return
	if not tale and plan.has_draft():
		kit.mastery+=1
	if is_extra:
		kit.extras+=1
	if battle:
		kit.heal(15 if is_family else 6)
	if not tale:
		kit.shield=0
	if tale:
		_story_rewards()
	else:
		draft_at=history.size()-1
		card_sets=_offers(plan,false)
		if card_sets.is_empty():
			draft_at=-1
	stage+=1
	_start_stage()
	_play_scene()
	_show_cards()

func update(dt: float, movement: Vector2, fire: bool, sprint: bool) -> void:
	if scene:
		if scene.id=="ride":
			elapsed+=minf(dt,scene.shot.seconds-scene.age)
		var previous_beat := scene.beat()
		scene_sound=scene.advance(dt)
		if scene.age>=scene.shot.seconds:
			skip_scene()
		elif previous_beat!=scene.beat():
			voice=scene.voice()
		return
	door_time=maxf(0,door_time-dt)
	gain_left=maxf(0,gain_left-dt)
	notice_time=maxf(0,notice_time-dt)
	scene_time=maxf(0,scene_time-dt)
	if phase=="arrival":
		if scene_time<=1.6:
			_enter("won")
		return
	star_time=maxf(0,star_time-dt)
	if phase=="walk":
		if busy>=0:
			elapsed+=dt
			work_left-=dt
			if work_left<=0:
				_finish_errand()
			return
		if tale:
			for box in growth_boxes():
				if box.id not in discovered and outside.distance_to(box.at)<780:
					discovered.append(box.id)
					is_dirty=true
		_show_cards()
		if is_family and kit.hp<kit.maximum():
			recovery+=dt
			if recovery>=5:
				kit.heal(2)
				recovery=4
		elapsed+=dt
		walker.tick(dt)
		dash_cd=maxf(0,dash_cd-dt)
		dash_left=maxf(0,dash_left-dt)
		var speed := world_speed(sprint)
		if dash_left>0:
			movement=dash_axis
			speed=1000
		var before := outside
		outside=town.slide(outside,movement*Field.PLANE*speed*dt)
		walker.step(outside)
		_check_turn(before,movement,dt)
		_escort()
		if tale and plan.activity=="cross" and tale.step==1 and can_help() and movement.is_zero_approx():
			together=minf(1,together+dt)
			companion=companion.move_toward(outside-Vector2(92,-7),dt*160)
		else:
			together=0
		_detect()
		return
	if phase=="inside":
		super.update(dt,movement,false,sprint)
		if is_making_way() and position_inside.distance_to(inside_goal())<62:
			tale.step=2
			_play_scene()
		if is_working() and not can_interact_inside():
			tale.is_playing=false
			is_dirty=true
		return
	if phase!="fight":
		return
	elapsed+=dt
	recovery=0
	var was_clear := battle.is_cleared
	# 闪避和吃饭优先于普攻。按着赶路键进战也不必松键再按，留给玩家专心走位。
	var is_sprinting := sprint and not movement.is_zero_approx()
	var is_attacking := (is_auto or fire) and not battle.enemies.is_empty()
	battle.update(dt,movement,is_attacking,is_sprinting)
	if battle.escort!=Vector2.ZERO and not battle.field.escort_stops.is_empty():
		companion=battle.escort
	if kit.hp==0:
		_enter("lost")
		voice="lost"
	elif camp>=0 and not plan.is_tower and battle.hero.pos.distance_to(plan.center)>950 and not battle.is_cleared:
		_leave_camp(false)
	elif battle.is_cleared:
		if camp>=0:
			_leave_camp(not battle.is_failed)
			return
		if not was_clear:
			is_dirty=true
		finish_time+=dt
		if plan.is_boss or (finish_time>0.9 and battle.can_finish()) or ((battle.hero.pos-point())/Field.RADIUS).length()>=1:
			_finish_stage()

func snapshot() -> Dictionary:
	var state := super.snapshot()
	if tale:
		state.tale=Progress.capture(tale,["points"])
	var road := {}
	for key in WALK_SAVE:
		road[key]=get(key)
	if checkpoint.has("entry"):
		road.entry=checkpoint.entry
	if scene:
		road.scene={"id":scene.id,"age":scene.age}
	if scene_seconds>0:
		road.scene_seconds=scene_seconds
	state.street=road.duplicate(true)
	if tale:
		state.unlocked=story+1
		state.check=hash(state)
	return state

func _valid_exploration(done,boxes,seen,rooms,wins,cart,latch) -> bool:
	if not done is Array or not boxes is Array or not seen is Array or not rooms is Array or not wins is Array:
		return false
	if not cart is bool or not latch is bool or cart!=(23 in done) or latch!=(24 in done):
		return false
	for i in done:
		if not i is int or i not in range(Errands.POINTS.size()) or done.count(i)!=1:
			return false
	for i in 2:
		var ids: Array=boxes if i==0 else seen
		for id in ids:
			if ids.count(id)!=1 or not id is String:
				return false
			if id=="lane" or id.begins_with("tower") and id in wins:
				continue
			if i==1 or id not in Indoor.TREASURE.map(func(room_index):return "room"+str(room_index)) or id.substr(4).to_int() not in rooms:
				return false
	return true

func _valid_route() -> bool:
	if not is_auto or kit.weapon not in kit.unlocked_weapons or history.size()!=stage-int(phase!="arrival"):
		return false
	if kit.hp<=0 and phase!="lost" or scene_time<0 or finish_time<0:
		return false
	# 地图会直接画出每段足迹。缺少路标的旧记录不能当作可继续的冒险。
	var stations := []
	var extra_count := 0
	for i in history.size():
		var row: Dictionary=history[i]
		if not row.get("site") is Dictionary or not row.get("station") is int:
			return false
		var site: Dictionary=row.site
		if tale and (not tale.valid_site(site,story,i+1) or row.extra):
			return false
		if not site.get("at") is Vector2 or not site.at.is_finite() or not town.bounds.has_point(site.at):
			return false
		if site.get("zone")!=row.zone or site.get("station")!=row.station or site.get("name")!=row.name:
			return false
		if not site.get("room") is int or site.room< -1 or site.room>=C.HOUSES.size():
			return false
		var is_last: bool=i+1==Plan.LENGTH[story]
		if (row.path=="boss")!=is_last or site.get("route")!=("road" if is_last else row.path):
			return false
		if story==4 and i in [1,2,3]:
			if row.station not in C.STATIONS or row.station!=row.zone:
				return false
			stations.append(row.station)
		elif row.station!=-1:
			return false
		elif story==3 and (i==1 or i==2 and not tale):
			stations.append(row.zone)
		extra_count+=int(row.extra)
	if lights!=stations or kit.extras!=extra_count or (kit.mastery!=mini(10,kit.star_level) if tale else kit.mastery!=mini(history.size(),Plan.LAST_DRAFT[story])):
		return false
	if flags.get("ticket",false) and (story!=4 or stage<7 or not flags.get("power",false)):
		return false
	return true

func _restore_plan(data: Dictionary) -> bool:
	var road: Dictionary=data.street
	for key in WALK_SAVE:
		if not road.has(key) or typeof(road[key])!=typeof(get(key)):
			return false
		if road[key] is Vector2 and not road[key].is_finite():
			return false
		if road[key] is float and not is_finite(road[key]):
			return false
		set(key,road[key])
	for ids in [visited,opened]:
		for id in ids:
			if not id is int or id not in range(C.HOUSES.size()) or ids.count(id)>1:
				return false
	chores.clear()
	box_count=-1
	if tale:
		camps=Camps.sites(town,story,seed_value)
	var valid_ids := camps.map(func(site):return site.id)
	for id in cleared:
		if id not in valid_ids or cleared.count(id)!=1:
			return false
	if camp< -1 or camp>=camps.size() or camp>=0 and (phase not in ["fight","lost"] or camps[camp].id in cleared):
		return false
	if tale:
		if not _valid_exploration(repaired,treasures,discovered,opened,cleared,is_cart_moved,is_latch_open):
			return false
		if busy< -1 or busy>=Errands.POINTS.size() or busy in repaired or (busy>=0)!=(work_left>0) or work_left<0 or work_left>1.2:
			return false
		if dash_axis.length()>1.01 or dash_cd<0 or dash_cd>0.85 or dash_left<0 or dash_left>0.18 or recovery<0 or recovery>5 or (prize!="replace" and replacement!=""):
			return false
	if not _valid_route() or caches.size()>(32 if tale else history.size()):
		return false
	if flags.has("rally") and (not tale or story!=4 or stage!=6 or phase not in ["walk","inside","house","swap"]):
		return false
	var seen := []
	for box in caches:
		if not box is Dictionary or not box.get("at") is Vector2 or not box.at.is_finite() or box.get("key") not in Kit.SUPPLIES:
			return false
		if not box.get("open") is bool or not box.get("stage") is int or box.stage not in range(1,9 if tale else stage):
			return false
		if [box.stage,box.at] in seen or not town.bounds.has_point(box.at):
			return false
		seen.append([box.stage,box.at])
	var is_combat := phase in ["fight","lost","arrival"]
	if is_combat!=data.has("battle") or is_combat==checkpoint.is_empty():
		return false
	if is_combat:
		if not checkpoint.get("entry") is Vector2 or not checkpoint.entry.is_finite() or checkpoint.entry!=road.get("entry"):
			return false
	if phase in ["house","swap"] and room_id<0:
		return false
	if phase=="swap" and (previous!="house" or swap_item!=Indoor.pocket(room_id,1) or kit.pocket==""):
		return false
	if phase not in ["house","swap"] and not options.is_empty():
		return false
	_gates()
	if busy>=0 and (not tale or phase!="walk" or not chores[busy].open or outside.distance_to(chores[busy].at)>135):
		return false
	if not town.free_at(outside) or tale and not Tale.accessible(story,outside):
		return false
	_find_stops()
	if stop not in range(sites.size()) or active_site().station!=station or active_site().route!=route:
		return false
	var is_at_task := tale!=null and tale.is_playing
	mark(stop)
	if phase in ["house","swap"] and (early_visit(room_id) or not has_errand(room_id)):
		return false
	if tale:
		var steps := 3 if plan.room in [6,17] else tale.count(plan.activity)
		if tale.step<0 or tale.step>=steps or (tale.step>0 and plan.room in [6,17] and not has_errand(plan.room)):
			return false
		if tale.step>0 and not card_sets.is_empty() and prize=="":
			return false
		if is_at_task and phase=="inside":
			if not has_story_job() or room_id!=6:
				return false
		elif is_at_task and (phase!="walk" or plan.activity not in Tale.WORK or not tale.points.is_empty() or not card_sets.is_empty() or Field.area_distance(outside,point())>206):
			return false
		tale.is_playing=is_at_task
	_walker()
	if camp>=0:
		plan=Camps.encounter(town,camps[camp],seed_value,is_family)
	if pending_cards.size()>32 or not pending_cards.all(func(kind):return kind in ["skill","forge","relic"]):
		return false
	if tale and not tale.valid_history(story,stage,kit):
		return false
	if tale:
		for chapter in tale.past.size():
			var row: Dictionary=tale.past[chapter]
			if not Tale.accessible(chapter,row.at):
				return false
			if not _valid_exploration(row.get("repaired",[]),row.get("treasures",[]),row.get("discovered",[]),row.get("opened",[]),row.get("cleared",[]),row.get("cart",false),row.get("latch",false)):
				return false
			for key in ["visited","opened","cleared","repaired","treasures","discovered"]:
				var ids=row.get(key,[])
				if not ids is Array:
					return false
				for id in ids:
					if id not in get(key) or ids.count(id)!=1:
						return false
			var old_boxes=row.get("boxes",[])
			if not old_boxes is Array or old_boxes.size()>caches.size():
				return false
			for i in old_boxes.size():
				var old=old_boxes[i]
				if not old is Dictionary or not old.get("open") is bool or old.open and not caches[i].open:
					return false
				for key in ["at","key","stage"]:
					if old.get(key)!=caches[i][key]:
						return false
	if prize!="":
		return prize in ["skill","forge","relic","replace"] and phase=="walk" and card_sets==_choices(prize) and (prize!="replace" or replacement in kit.eligible(Kit.RELICS))
	if card_sets.is_empty():
		return draft_at==-1
	if draft_at!=stage-2 or draft_at<0 or card_sets.size()>3 or phase!="walk":
		return false
	var row: Dictionary=history[draft_at]
	var prior := lights.filter(func(id):return id!=row.station)
	var old := tale.sites(town,story,draft_at+1,seed_value,prior,flags,0) if tale else Road.sites(town,story,draft_at+1,seed_value,prior,flags,0)
	if not row.site in old or row.path!=row.site.route or row.station!=row.site.station:
		return false
	if is_forging():
		if row.cards.size()!=2 or kit.rank(row.cards[0])<1 or not kit.owns(row.cards[1]) or kit.upgrade!="" or redrawn:
			return false
	elif not row.cards.is_empty():
		return false
	return card_sets==_offers(_reward_plan(),redrawn)

func restore(data: Dictionary) -> bool:
	if not data.get("street") is Dictionary or data.get("phase") not in ["walk","inside","house","swap","fight","lost","arrival"]:
		return false
	if data.has("tale"):
		var original:=data.duplicate()
		original.erase("check")
		if data.get("check")!=hash(original) or not data.get("story") is int or data.get("unlocked")!=data.story+1:
			return false
	tale=null
	scene=null
	scene_sound=""
	scene_seconds=0.0
	if data.has("tale"):
		tale=Tale.new()
		if not data.tale is Dictionary or not Progress.apply(tale,data.tale,["points"]):
			return false
	if not super.restore(data):
		return false
	if battle and (not battle.field.free_at(checkpoint.entry) or plan.is_indoor_only):
		return false
	if room and (not room.free_at(position_inside) or is_working() and not can_interact_inside()):
		return false
	var time=data.street.get("scene_seconds",0.0)
	if not time is float or not is_finite(time) or time<0 or time>60:
		return false
	scene_seconds=time
	if data.street.has("scene"):
		var saved=data.street.scene
		if not saved is Dictionary or saved.get("id") not in Interlude.SHOTS:
			return false
		if not (can_ride() if saved.id=="ride" else saved.id==Interlude.expected(self)):
			return false
		if not saved.get("age") is float or not is_finite(saved.age) or saved.age<0 or saved.age>=Interlude.SHOTS[saved.id].seconds:
			return false
		if is_working():
			return false
		scene=Interlude.new(saved.id,saved.age)
		if saved.id=="fair":
			lit_at[9]=elapsed+scene_seconds+1.0
	if phase=="fight" or phase=="lost":
		for z in battle.enemies:
			if z.is_leader and z.maximum!=plan.leader_health():
				return false
	is_dirty=false
	return true

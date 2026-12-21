extends RefCounted

const C := preload("res://game/catalog.gd")
const Town := preload("res://game/town.gd")
const Room := preload("res://game/room.gd")
const Combat := preload("res://game/combat.gd")
const Journey := preload("res://game/journey.gd")
const Actor := preload("res://game/actor.gd")
const Growth := preload("res://game/growth.gd")
const Stories := preload("res://game/stories.gd")
const Defense := preload("res://game/defense.gd")
const WAVES := {
	4:[["pot","runner","walker","walker","pot"],["pot","runner","pot","orange","walker","runner","pot"]],
	5:[["drum","walker","runner","walker","runner"],["drum","runner","drum","walker","runner","pot","orange"]],
	7:[["door","frog","walker","frog","door"],["door","door","frog","runner","orange","frog","door"]],
	9:[["drum","runner","orange","walker","door","runner","pot","runner"],
		["drum","drum","runner","runner","frog","door","orange","orange","walker","runner","pot","walker"]]
}
const GOODS := ["恢复 40 点生命","恢复 30 点生命","庭院东门已打开","城门口的僵尸被引开了","草捆撞得更远了",
	"风车田的追兵少两只","大招已准备好","多一层护盾","恢复 40 点生命，小心仓库！","恢复 30 点生命",
	"诱饵引开追兵 10 秒","开闸后水流更强","多一层护盾","乐园第一波少两只追兵","回满生命","多一层护盾","纪念章已收进背包"]
var plan: Stories
var crates: Array[Vector2] = []
var is_holding_attack := false
var follower := Vector2.INF
var trail := PackedVector2Array()
var town: Town
var run: Journey
var fight: Combat
var stage := -1
var wave := 0
var rest := 0.0
var zone := 1
var room_id := -1
var key_pos := Vector2.INF
var is_paused_wave := false
var outdoors := []
var indoor_enemies := {}
var encountered := {}
var hay := []
var cooldowns := {}
var goal_id := -1
var tower_goal := -1
var is_home_goal := false
var is_marked := false
var lit_at := {}
var guide := PackedVector2Array()
var route_length := 0.0
var next_point := Vector2.ZERO
var bridge := -1
var is_blocked := false
var route_remaining := 0.0
var guide_timer := 0.0
var destination := Vector2.INF
var toast := ""
var toast_time := 0.0
var is_dirty := false
var ambush_delay := 4.0
var random := RandomNumberGenerator.new()
var transition := 0.0

func _init(map: Town, progress: Journey) -> void:
	town=map
	run=progress
	# 用同一组初始门闩规划路线，途中打开便道不会改变读档后的箱子位置。
	town.reset_gates(Journey.new())
	plan=Stories.new(town,run.story,run.growth.seed_value,run.is_legacy_layout)
	crates.assign(plan.supplies)
	for p in town.crates:
		if town.free_at(p,Vector2(38,31)) and not plan.points.any(func(q):return p.distance_to(q)<142):
			crates.append(p)
	_restart()

func _restart() -> void:
	town.reset_gates(run)
	fight=Combat.new(run,town,plan.start_point(run))
	follower=fight.hero.pos
	trail.clear()
	is_holding_attack=false
	fight.invulnerable=3.0
	stage=-1
	wave=0
	rest=0
	room_id=-1
	zone=C.nearest_zone(fight.hero.pos)
	is_paused_wave=false
	encountered.clear()
	indoor_enemies.clear()
	ambush_delay=4.0
	guide_timer=0
	guide.clear()
	destination=Vector2.INF
	outdoors.clear()
	cooldowns.clear()
	key_pos=Vector2.INF
	hay.clear()
	for j in range(3):
		hay.append({"pos":town.movable["hay"+str(j)],"v":Vector2.ZERO,"life":0.0,"cd":0.0,"hits":[]})
	goal_id=-1
	lit_at.clear()
	select_goal()
	message(Stories.GOALS[run.story] if run.elapsed==0 else "从"+C.ZONES[zone][0]+"继续")
	if fight.hero.pos==C.orchard_start():
		_group(["walker","walker"],fight.hero.pos,-1,398)
		# 第一次站在原地听精灵说话时，留出欢迎和移动提示的时间。
		if run.elapsed==0 and not run.growth.is_skipped:
			for z in fight.enemies:
				z.delay=6.8
	transition=0.32
	_deal()

func _deal() -> void:
	var growth := run.growth
	if growth.pending.is_empty():
		return
	growth.deal(run.hero_id)
	fight.cancel()
	is_dirty=true

func choose(index: int) -> String:
	var id := run.growth.take(index)
	if id.is_empty():
		return ""
	if id.ends_with("_heart"):
		fight.heal(20)
	message("获得了「"+Growth.CARDS[id][0]+"」")
	fight.sound("flower")
	is_dirty=true
	_deal()
	return id

func has_chest() -> bool:
	return run.growth.has_sealed_chest(room_id)

func wants_chest() -> bool:
	if not has_chest():
		return false
	if room_id in run.supplies or (room_id==0 and fight.hero.hp>=run.max_hp()):
		return true
	return fight.hero.pos.distance_to(fight.map.chest)<fight.hero.pos.distance_to(fight.map.loot)


func retry() -> void:
	run.retries+=1
	_restart()
	is_dirty=true

func message(text: String) -> void:
	toast=text
	toast_time=3.0

func set_goal(id: int, is_house := false, is_custom := false, tower_index := -1) -> void:
	tower_goal=tower_index
	is_marked=is_custom
	goal_id=id
	is_home_goal=is_house
	if run.story==Stories.TRAIN and not is_house and tower_goal<0 and id in run.targets():
		plan.arrange_train(town,run.lights,id)
	guide_timer=0
	guide.clear()

func mark_tower(index: int) -> void:
	if index<0 or index>=plan.towers.size() or index in run.growth.defended:
		return
	set_goal(C.nearest_zone(plan.towers[index]),false,true,index)

# 自选电站时，任务列表和地图高亮都跟着实际要去的电站走。
func mission_index() -> int:
	if run.story==Stories.TRAIN and not is_home_goal and tower_goal<0 and goal_id in run.targets():
		return plan.zones.find(goal_id)
	return plan.step(run)

func select_goal() -> void:
	if stage>=0:
		set_goal(stage)
	elif run.is_boss:
		set_goal(17,true)
	else:
		set_goal(plan.zones[plan.step(run)])

func is_story_target() -> bool:
	return run.story!=Stories.TRAIN and not is_home_goal and not is_marked and room_id<0

func escorting() -> bool:
	return (run.story==Stories.APPLES and run.chapter==3) or (run.story==Stories.BRIDGE and run.chapter==2)

func _escort() -> void:
	if not escorting():
		return
	var p := fight.hero.pos
	if trail.is_empty() or trail[-1].distance_to(p)>12:
		trail.append(p)
	while trail.size()>1 and (trail.size()>11 or follower.distance_to(p)>155):
		follower=trail[0]
		trail.remove_at(0)

func target() -> Vector2:
	if room_id>=0:
		if room_id==17 and run.is_boss:
			return fight.map.side
		if wants_chest():
			return fight.map.chest
		if room_id!=17 and not run.supplies.has(room_id) and not _full_healing():
			return fight.map.loot
		return fight.map.front
	if tower_goal>=0:
		return plan.towers[tower_goal]
	if is_story_target():
		return plan.points[run.chapter]
	if is_home_goal:
		return C.door(goal_id)
	if run.story==Stories.TRAIN and goal_id==0 and not run.is_key:
		if key_pos.is_finite():
			return key_pos
		for z in fight.enemies:
			if z.stage==0 and z.kind=="pot" and z.hp>0:
				return z.pos
	if town.devices.has(goal_id):
		return town.devices[goal_id]
	return C.zone(goal_id)

func _full_healing() -> bool:
	return room_id in [0,14] and fight.hero.hp>=fight.hero.maximum

func target_name() -> String:
	if room_id>=0:
		if room_id==17 and run.is_boss:
			return "站台门"
		if wants_chest():
			return "宝箱"
		return C.HOUSES[room_id][3] if room_id!=17 and not run.supplies.has(room_id) and not _full_healing() else "正门"
	if tower_goal>=0:
		return Growth.TITLES[run.growth.kind(tower_goal)]
	if is_story_target():
		return Stories.LABELS[run.story][run.chapter]
	if is_home_goal:
		return C.HOUSES[goal_id][0]
	if run.story==Stories.TRAIN and goal_id==0 and not run.is_key:
		if key_pos.is_finite():
			return "金钥匙"
		if encountered.has(0):
			return "铁锅怪"
	return C.ZONES[goal_id][0]

func objective() -> String:
	if fight.guard.active():
		var guard := fight.guard
		if guard.outside>0:
			return "快回到圈里！还剩 %d 秒"%ceili(5-guard.outside)
		return "保护%s　还剩 %d 秒"%[Growth.TITLES[guard.kind],ceili(guard.left)]
	if room_id>=0:
		if room_id==17:
			return "从正门或侧门出去" if run.story!=Stories.TRAIN else ("从站台门上车" if run.is_boss else "先到站前打败大脚怪")
		if wants_chest():
			return "打开屋里的宝箱"
		return "从正门或侧门出去" if run.supplies.has(room_id) or _full_healing() else "寻找"+C.HOUSES[room_id][3]
	if tower_goal>=0 and (stage<0 or is_paused_wave):
		return "去挑战"+target_name() if stage<0 else "先完成当前战斗，再守塔"
	if is_marked and (run.story!=Stories.TRAIN or is_home_goal or goal_id not in run.targets()) and (stage<0 or is_paused_wave):
		return "去"+target_name()+"看看" if route_length>130 else "已到"+target_name()
	if is_paused_wave:
		return "回到"+C.ZONES[stage][0]+"继续战斗"
	if stage>=0:
		if run.story in [Stories.APPLES,Stories.CLOCK]:
			return "打败"+Stories.BOSSES[run.story]+"和追兵"
		if stage==11:
			for enemy in fight.enemies:
				if enemy.kind=="boss" and enemy.hp>0:
					return "清完追兵，打败大脚怪"
			return "还剩 %d 只追兵" % remaining()
		if rest>0:
			return "第二波就要来了"
		return "第 %d 波　还剩 %d 只" % [wave+1,remaining()]
	if run.story!=Stories.TRAIN:
		return Stories.TASKS[run.story][run.chapter]
	if not run.is_key:
		return "捡起金钥匙" if key_pos.is_finite() else "打败集市的铁锅怪"
	if run.lights.size()<3:
		return "点亮电站  %d / 3" % run.lights.size()
	if not run.is_fair:
		return "启动乐园的总开关"
	if not run.is_boss:
		return "去末班车站迎战"
	return "进候车大厅上车"

func _refresh_route(dt: float) -> void:
	var p := fight.hero.pos
	var end := target()
	var distance := p.distance_to(end)
	guide_timer-=dt
	if fight.guard.active() or (stage>=0 and not is_paused_wave and room_id<0):
		guide.clear()
		bridge=-1
		is_blocked=false
		next_point=p
		route_length=0
		return
	var is_off_course := not guide.is_empty() and p.distance_to(guide[0])>148 and guide.size()>1
	if destination.distance_to(end)>60 or (guide_timer<=0 and (guide.is_empty() or is_off_course or is_blocked or not fight.map.can_see(p,guide[0],Town.BODY))):
		destination=end
		guide_timer=0.45
		bridge=-1
		guide.clear()
		route_remaining=0
		if distance<640 and fight.map.can_see(p,end,Town.BODY):
			guide.append(end)
		elif room_id<0 and not is_home_goal and stage<0 and (not is_marked or (run.story==Stories.TRAIN and tower_goal<0 and goal_id in run.targets())):
			guide=plan.follow(town,run,p,end)
		else:
			guide=fight.map.path(p,end)
		is_blocked=guide.is_empty() or guide[-1].distance_to(end)>105
		for j in range(1,guide.size()):
			route_remaining+=guide[j].distance_to(guide[j-1])
		if room_id<0:
			bridge=_next_bridge()
	if guide.is_empty():
		next_point=p
		route_length=0
		return
	# 行走中只裁掉已走过的节点，精灵、地图和里程共用相同路径。
	var ahead := 0
	for j in range(1,mini(guide.size(),9)):
		if p.distance_squared_to(guide[j])<=p.distance_squared_to(guide[ahead]) and fight.map.can_see(p,guide[j],Town.BODY):
			ahead=j
	for i in ahead:
		route_remaining-=guide[0].distance_to(guide[1])
		guide.remove_at(0)
	if guide_timer<=0 and room_id<0:
		bridge=_next_bridge()
		guide_timer=0.36
	route_length=maxf(distance,p.distance_to(guide[0])+route_remaining)
	next_point=fight.map.ahead(p,guide,7)
	# 看得见电箱不代表能贴着旁边的围栏直走，最后几步也要给人物留宽度。
	if distance<115 and fight.map.can_see(p,end,Town.BODY):
		next_point=end
		route_length=distance

func _next_bridge() -> int:
	for j in range(0,mini(guide.size(),26),2):
		var point := guide[j]/C.SCALE
		for k in C.BRIDGES.size():
			var b: Array=C.BRIDGES[k]
			if absf(point.x-b[0])<b[2]*0.49 and absf(point.y-b[1])<b[3]*0.5:
				return k
	return -1

func next_hint() -> String:
	if fight.guard.active():
		return "赶走正在打塔的追兵" if fight.guard.outside<=0 else "离开光圈五秒，挑战就结束了"
	if is_blocked:
		return "前面走不通，打开地图换个目标"
	if not interaction().is_empty() and route_length<120:
		return interaction().text
	if bridge>=0:
		var direction := "向右" if next_point.x>fight.hero.pos.x else "向左"
		if absf(next_point.x-fight.hero.pos.x)<24:
			direction=""
		return direction+"走过"+["北石桥","北木桥","木桥","南石桥"][bridge]
	if route_length<125:
		return target_name()+"就在附近"
	var v := (next_point-fight.hero.pos).normalized()
	var arrow: String=["东","东南","南","西南","西","西北","北","东北"][posmod(roundi(v.angle()/(PI/4.0)),8)]
	return "向"+arrow+"走"

func remaining() -> int:
	var count := 0
	for z in fight.enemies:
		if z.stage==stage and z.hp>0:
			count+=1
	return count

func _checkpoint(id: int, note: String) -> void:
	run.last=id
	run.camp=-1
	lit_at[id]=fight.time
	stage=-1
	wave=0
	is_paused_wave=false
	rest=0
	is_dirty=true
	fight.sound("checkpoint")
	fight.effect("ring",fight.hero.pos,Color("fff28b"),182,0.9)
	message(note)
	select_goal()

func _group(kinds: Array, center: Vector2, event: int, distance: float) -> void:
	var extra := run.growth.extra_enemies(kinds.size(),wave)
	if extra>0:
		kinds=kinds.duplicate()
		for i in extra:
			kinds.append("walker" if i%2==0 else "runner")
	for j in kinds.size():
		var offset := Vector2.RIGHT.rotated(float(j)*TAU/kinds.size()+wave*0.67)*distance*Combat.STRIDE
		var pt := center+offset
		if pt.distance_to(fight.hero.pos)<150:
			pt+=offset*0.6
		for attempt in 9:
			var spawn := fight.map.safe(pt)
			if spawn.is_finite() and spawn.distance_to(fight.hero.pos)>124 and not fight.map.path(spawn,center).is_empty():
				pt=spawn
				break
			offset=offset.rotated(0.78)*0.97
			pt=center+offset
		var z := fight.spawn(kinds[j],pt,event,wave==1 and j==0 and event>=4 and event!=11)
		fight.effect("ring",z.pos,Color("c895ff"),65,0.55)

func _start_wave() -> void:
	var kinds: Array
	if run.story==Stories.BRIDGE:
		kinds=["walker","pot","runner","orange","walker"] if wave==0 else ["door","frog","pot","drum","runner","walker","orange"]
	else:
		kinds=WAVES[stage][wave].duplicate()
	if (stage==4 and run.supplies.has(5)) or (stage==9 and run.supplies.has(13) and wave==0):
		kinds.pop_back()
		if stage==9:
			kinds.pop_back()
	_group(kinds,C.zone(stage),stage,453.0)
	if wave==1 and run.story in [Stories.PARK,Stories.BRIDGE] and stage in [8,9]:
		_leader("door" if stage==8 else "frog",515 if stage==8 else 765)
	fight.sound("boss-warning")
	message(C.ZONES[stage][3])

func _leader(kind: String, hp: int) -> void:
	var z := fight.spawn(kind,C.zone(stage)+Vector2(180,83),stage,true)
	z.is_leader=true
	z.maximum=run.growth.enemy_hp(hp)
	z.hp=z.maximum
	z.height=135
	fight.sound("boss-warning")

func _advance_task() -> void:
	var done: int=plan.zones[run.chapter]
	run.chapter+=1
	follower=fight.hero.pos
	trail.clear()
	fight.heal(20)
	_checkpoint(done,Stories.TASKS[run.story][run.chapter])

func _story_interact() -> void:
	var id: int=plan.zones[run.chapter]
	var final := run.chapter==plan.points.size()-1
	if not final and not (run.story==Stories.PARK and run.chapter in [1,2]):
		_advance_task()
		return
	stage=id
	set_goal(stage)
	wave=0
	rest=0
	fight.enemies=fight.enemies.filter(func(z):return z.stage!=-1)
	if run.story in [Stories.APPLES,Stories.CLOCK]:
		var apples := run.story==Stories.APPLES
		_group(["walker","walker"] if apples else ["runner","walker","pot","walker"],C.zone(stage),stage,375)
		_leader("walker" if apples else "drum",360 if apples else 480)
		message("赶走"+Stories.BOSSES[run.story]+"，保护"+("苹果车" if apples else "大钟"))
	else:
		_start_wave()

func _begin(id: int) -> void:
	if stage>=0:
		message("先回"+C.ZONES[stage][0]+"清掉追兵")
		set_goal(stage)
		return
	if not run.is_key:
		message("先从喷泉集市拿回金钥匙")
		set_goal(0)
		return
	if id==9 and run.lights.size()!=3:
		message("还缺 %d 座电站" % (3-run.lights.size()))
		select_goal()
		return
	fight.enemies=fight.enemies.filter(func(z): return z.stage!=-1 or z.pos.distance_to(fight.hero.pos)>850)
	stage=id
	set_goal(id)
	wave=0
	rest=0
	_start_wave()

func _finish_wave() -> void:
	if run.story!=Stories.TRAIN and (run.story in [Stories.APPLES,Stories.CLOCK] or wave==1):
		if stage in C.STATIONS and run.story==Stories.PARK:
			run.light(stage)
			_advance_task()
		else:
			run.is_won=true
			run.is_fair=run.story==Stories.PARK
			stage=-1
			is_dirty=true
			fight.sound("checkpoint")
	elif stage==11:
		run.is_boss=true
		_checkpoint(11,"大脚怪倒下了！从候车大厅上车")
	elif wave==0:
		rest=2.7
		fight.heal(12)
		fight.sound("tower-chime")
	elif stage==9:
		run.is_fair=true
		fight.heal(run.max_hp())
		fight.sound("whistle")
		_checkpoint(9,"摩天轮亮了！从南石桥去车站")
	else:
		run.light(stage)
		fight.heal(25)
		var rewards := {4:"风车转起来了！",5:"钟声响了！",7:"水车开始发电啦！"}
		_checkpoint(stage,rewards[stage])

func _boss() -> void:
	stage=11
	set_goal(11)
	fight.is_called=false
	fight.spawn("boss",C.zone(11)+Vector2(260,-55),11)
	_group(["walker","pot","runner"],C.zone(11),11,425)
	fight.sound("boss-warning")
	message("躲开红圈和冲刺，等大脚怪喘气再打")

func _events(dt: float) -> void:
	_escort()
	if fight.guard.active():
		fight.guard.tick(self,dt)
		return
	var p := fight.hero.pos
	var center := C.zone(zone)
	if not encountered.has(zone) and p.distance_to(center)<570 and stage<0:
		encountered[zone]=true
		if run.story==Stories.TRAIN and zone==0 and not run.is_key and not key_pos.is_finite():
			_group(["walker","pot","orange","runner","walker"],center,0,316)
			message("铁锅怪拿着钥匙，追上它！")
		elif zone==1:
			_group(["walker","walker"],center,-1,424)
		elif zone in [2,3,6,8,10]:
			_group(["runner","walker","orange"],center,-1,395)
	if run.story==Stories.TRAIN and not run.is_boss and run.is_fair and stage<0 and p.distance_to(C.zone(11))<556:
		_boss()
	if not run.is_key and p.distance_to(key_pos)<67:
		run.is_key=true
		key_pos=Vector2.INF
		_checkpoint(0,"拿到了金钥匙！按 M 选一座电站")
	if stage>=0 and not is_paused_wave:
		if rest>0:
			rest=maxf(0.0,rest-dt)
			if rest<=0:
				wave=1
				_start_wave()
		elif remaining()==0:
			_finish_wave()
	if stage<0 and not run.is_won:
		_road_patrol(dt)
	if p.distance_to(town.devices.bell)<68 and cooldowns.get("bell",0)<=0:
		fight.shock(town.devices.bell,535,Vector2.ZERO,38,2.0)
		cooldowns.bell=8.0
	_tick_hay(dt)

func _road_patrol(dt: float) -> void:
	ambush_delay-=dt
	if ambush_delay>0 or run.is_boss:
		return
	var p := fight.hero.pos
	var start := p.distance_to(C.orchard_start())<830
	var progress := float(plan.step(run))/maxi(plan.points.size()-1,1)
	var limit := 4 if start else 6+run.story+roundi(progress*(3+run.story*3))
	if not start:
		limit+=run.growth.extra_enemies(limit)
	var total := 0
	for z in fight.enemies:
		if z.hp>0 and z.pos.distance_to(p)<900:
			total+=1
	if total>=limit or p.distance_to(target())<470 or p.distance_to(key_pos)<620:
		ambush_delay=1.5
		return
	ambush_delay=random.randf_range(2.9,4.8) if not start else 7
	var facing := fight.hero.face
	if guide.size()>6:
		facing=p.direction_to(guide[mini(16,guide.size()-1)])
	var group := ["walker","walker","walker","runner","orange","pot","frog","drum","door"]
	var max_kind := mini(8,3+int(progress*4)+int(run.story>1))
	var size := mini(limit-total,2 if start else 3+run.story/2+int(progress*2))
	if not start:
		size=mini(limit-total,size+run.growth.extra_enemies(size,int(run.elapsed/4)))
	for i in size:
		var dir := facing.rotated(random.randf_range(-0.52,0.52))
		if i==size-1 and not start:
			dir=dir.rotated(1.65)
		var spot := town.safe(p+dir*Vector2(805,555))
		if not spot.is_finite() or spot.distance_to(p)<430:
			continue
		var path := town.path(spot,p)
		if path.is_empty() or path.size()>35:
			continue
		var type: String=group[random.randi_range(0,max_kind)]
		fight.spawn(type,spot,-1,not start and i==0 and progress>0.4 and random.randf()<0.15)
		fight.effect("ring",spot,Color("c895ff"),43,0.5)

func nearby_tower(distance: float) -> int:
	if room_id>=0 or stage>=0 or fight.guard.active() or cooldowns.get("tower",0)>0:
		return -1
	for i in plan.towers.size():
		var p := plan.towers[i]
		if i not in run.growth.defended and fight.hero.pos.distance_to(p)<distance and town.can_see(fight.hero.pos,p):
			return i
	return -1

func nearby_crate() -> int:
	if room_id>=0 or fight.guard.active():
		return -1
	for i in crates.size():
		if fight.hero.pos.distance_squared_to(crates[i])<210*210 and i not in run.growth.broken and town.can_see(fight.hero.pos,crates[i]):
			return i
	return -1

func _break_box(is_new_press: bool) -> void:
	if fight.dodge_left>0 or transition>0:
		return
	var tower := nearby_tower(204)
	if tower>=0 and is_new_press:
		if tower_goal==tower:
			select_goal()
		fight.guard.begin(self,tower)
		return
	var box := nearby_crate()
	if box>=0:
		run.growth.broken.append(box)
		fight.effect("paper",crates[box],Color.WHITE,68,0.42)
		fight.sound("flower")
		fight.heal(30)
		message(["苹果","绷带","药水"][box%3]+"　恢复 30 点生命")
		is_dirty=true

func _tick_hay(dt: float) -> void:
	for j in hay.size():
		var bale: Dictionary = hay[j]
		bale.cd=maxf(0,bale.cd-dt)
		if bale.life>0:
			bale.life-=dt
			bale.pos=town.slide(bale.pos,bale.v*dt)
			for z in fight.enemies:
				if z.is_awake and z.pos.distance_to(bale.pos)<104 and not bale.hits.has(z):
					bale.hits.append(z)
					fight.hit(z,210,true)
		elif bale.cd==0:
			bale.pos=town.movable["hay"+str(j)]

func _switch_space(id: int, exit_side: bool) -> void:
	var former := room_id
	room_id=id
	var p := fight.hero.pos
	var chasing := []
	var keep := []
	for z in fight.enemies:
		if z.hp<=0:
			continue
		if z.stage==-1 and z.pos.distance_to(p)<175 and chasing.size()<2 and fight.map.can_see(z.pos,p):
			chasing.append(z)
		else:
			keep.append(z)
	fight.enemies.clear()
	if id>=0:
		outdoors=keep
		var inside := Room.new(id)
		fight.map=inside
		fight.hero.pos=inside.side if exit_side else inside.front
		if indoor_enemies.has(id):
			fight.enemies.assign(indoor_enemies[id])
			indoor_enemies.erase(id)
		elif id!=17 and id!=0:
			fight.spawn("walker",inside.loot+Vector2(77,20))
			if id in [3,5,8,10,12,14,16]:
				fight.spawn("walker",inside.loot+Vector2(-128,83))
		message(C.HOUSES[id][0])
	else:
		indoor_enemies[former]=keep
		fight.map=town
		fight.enemies.assign(outdoors)
		outdoors.clear()
		fight.hero.pos=town.back_doors[former] if exit_side else C.door(former)
		if is_home_goal and goal_id==former:
			select_goal()
		message("回到"+C.ZONES[C.nearest_zone(fight.hero.pos)][0])
	var side_dir := 1
	for z in chasing:
		var spot := fight.map.safe(fight.hero.pos+Vector2(68*side_dir,-31))
		z.pos=spot if spot.is_finite() and fight.map.can_see(fight.hero.pos,spot) else fight.hero.pos
		side_dir=-1
		z.is_awake=true
		z.path_timer=0
		z.origin=z.pos
		z.windup=0
		z.charge=0
		z.delay=1.55
		fight.enemies.append(z)
	fight.hero.face=Vector2.DOWN if id<0 else Vector2.UP
	fight.invulnerable=maxf(fight.invulnerable,1.2)
	fight.clear_space()
	trail.clear()
	follower=fight.hero.pos
	guide_timer=0
	guide.clear()
	transition=0.30

func _loot() -> void:
	if run.supplies.has(room_id):
		return
	if room_id in [0,14] and fight.hero.hp>=run.max_hp():
		message("生命已满，留着下次用")
		return
	run.supplies.append(room_id)
	match room_id:
		0,8:
			fight.heal(40)
			if room_id==8:
				fight.spawn("pot",fight.map.front)
		2,7,12:
			run.shields=mini(Growth.SHIELD_LIMIT,run.shields+1)
			if room_id==2:
				town.reset_gates(run)
		3:
			outdoors=outdoors.filter(func(z): return z.stage!=-1 or z.pos.distance_to(C.zone(3))>650)
		10:
			cooldowns["bait"]=10.0
		14: fight.heal(run.max_hp())
		1,9: fight.heal(30)
		6: fight.cooldown=0
		15: run.shields=mini(Growth.SHIELD_LIMIT,run.shields+1)
	var text: String = GOODS[room_id]
	if room_id==2:
		text="获得庭院钥匙和一层护盾"
	message(C.HOUSES[room_id][3]+"　"+text)
	fight.sound("flower")
	is_dirty=true

func interaction() -> Dictionary:
	var p := fight.hero.pos
	if fight.guard.active():
		return {}
	if room_id<0 and run.story!=Stories.TRAIN and stage<0 and p.distance_to(plan.points[run.chapter])<134 and town.can_see(p,plan.points[run.chapter]):
		var action: String=Stories.TASKS[run.story][run.chapter]
		if run.chapter==plan.points.size()-1:
			action=["送到庄园","敲响大钟","修好桥栏","打开总开关"][run.story]
		return {"action":"story","text":action}
	if room_id>=0:
		if room_id==17 and run.is_boss and p.distance_to(fight.map.side)<125:
			return {"action":"win","text":"登上末班车"}
		if has_chest() and p.distance_to(fight.map.chest)<99 and fight.map.can_see(p,fight.map.chest):
			return {"action":"chest","text":"打开宝箱"}
		if room_id!=17 and not run.supplies.has(room_id) and p.distance_to(fight.map.loot)<111 and fight.map.can_see(p,fight.map.loot):
			return {"action":"loot","text":"拿"+C.HOUSES[room_id][3]}
		if p.distance_to(fight.map.front)<101:
			return {"action":"front","text":"走出正门"}
		if p.distance_to(fight.map.side)<112:
			return {"action":"side","text":"从侧门出去"}
		return {}
	for id in C.HOUSES.size():
		if p.distance_to(C.door(id))<107 or p.distance_to(town.back_doors[id])<87:
			return {"action":"enter","id":id,"text":"进入"+C.HOUSES[id][0]}
	for id in C.STATIONS+[9]:
		if run.story==Stories.TRAIN and stage!=id and not run.lights.has(id) and (id!=9 or not run.is_fair) and p.distance_to(town.devices[id])<123:
			return {"action":"switch","id":id,"text":"启动"+("总开关" if id==9 else "电箱")}
	if p.distance_to(town.devices.valve)<134 and cooldowns.get("valve",0)<=0:
		return {"action":"valve","text":"开闸放水"}
	for j in hay.size():
		if p.distance_to(hay[j].pos)<126 and hay[j].cd==0:
			return {"action":"push","text":"推草捆","id":j}
	if run.lanterns<3 and p.distance_to(C.zone(6)+C.RUINS[run.lanterns])<110:
		return {"action":"lamp","text":"点亮石灯"}
	if not run.is_latch_open and p.distance_to(town.movable.latch)<128:
		return {"action":"latch","text":"翻开果园木闩"}
	if not run.is_cart_moved and p.distance_to(town.movable.cart)<142:
		return {"action":"cart","text":"推开路障"}
	return {}

func interact() -> void:
	if transition>0 or run.is_won or fight.hero.hp<=0 or fight.dodge_left>0 or not run.growth.pending.is_empty():
		return
	var choice := interaction()
	match choice.get("action",""):
		"enter":
			var id: int = choice.id
			_switch_space(id,fight.hero.pos.distance_to(town.back_doors[id])<87)
		"side","front":
			_switch_space(-1,choice.action=="side")
		"story": _story_interact()
		"loot": _loot()
		"chest":
			if run.growth.open_chest(room_id):
				if fight.hero.hp==fight.hero.maximum:
					run.shields=mini(Growth.SHIELD_LIMIT,run.shields+1)
					message("找到一面盾牌，能挡一次伤害")
				else:
					fight.heal(45)
					message("找到药水，恢复 45 点生命")
				fight.sound("flower")
				is_dirty=true
				guide_timer=0
		"switch": _begin(choice.id)
		"lamp":
			run.lanterns+=1
			is_dirty=true
			fight.sound("tower-chime")
			if run.lanterns==3:
				run.shields=mini(Growth.SHIELD_LIMIT,run.shields+1)
				message("三盏灯都亮了，获得一层护盾")
			else:
				message("还剩 %d 盏石灯" % (3-run.lanterns))
		"valve":
			var force := 171 if run.supplies.has(11) else 95
			fight.shock(town.devices.valve,682,Vector2(force,0),62,3.0)
			cooldowns.valve=6.0
		"push":
			var bale: Dictionary = hay[choice.id]
			bale.v=fight.hero.face.normalized()*610
			bale.cd=4.0
			bale.life=1.32 if run.supplies.has(4) else 0.95
			bale.hits.clear()
			fight.sound("block")
		"cart","latch":
			if choice.action=="cart":
				run.is_cart_moved=true
				message("城门通了")
			else:
				run.is_latch_open=true
				message("果园东边的便道通了")
			town.reset_gates(run)
			guide_timer=0
			guide.clear()
			is_dirty=true
			fight.sound("block")
		"win":
			run.is_won=true
			is_dirty=true
			fight.sound("whistle")

func _awake() -> void:
	is_paused_wave = stage>=0 and (room_id>=0 or fight.hero.pos.distance_to(C.zone(stage))>875)
	for j in range(fight.enemies.size()-1,-1,-1):
		var z := fight.enemies[j]
		var distance := z.pos.distance_to(fight.hero.pos)
		if z.stage==-1 and distance>1350 and room_id<0:
			fight.enemies.remove_at(j)
			continue
		z.is_awake=room_id>=0 or (not is_paused_wave if z.stage==stage and stage>=0 else z.stage in [Defense.SIEGE,Defense.CHASE] or distance<885)

func update(dt: float, move: Vector2, is_fire: bool, is_sprint: bool) -> void:
	if run.is_won or fight.hero.hp<=0 or not run.growth.pending.is_empty():
		return
	run.elapsed+=dt
	toast_time=maxf(0,toast_time-dt)
	transition=maxf(0,transition-dt)
	for k in cooldowns.keys():
		cooldowns[k]=maxf(0,cooldowns[k]-dt)
	_awake()
	if room_id<0 and cooldowns.get("bait",0)>0 and fight.lure_left<=0:
		fight.lure=fight.hero.pos
		fight.lure_left=cooldowns.bait
		cooldowns.bait=0
	var shields := run.shields
	var was_revived := run.growth.is_revived
	if is_fire and room_id<0 and (not is_holding_attack or fight.hero.delay<=0):
		_break_box(not is_holding_attack)
	is_holding_attack=is_fire
	fight.update(dt,move,is_fire,is_sprint)
	if run.shields!=shields or run.growth.is_revived!=was_revived:
		is_dirty=true
	_finish_step(dt)

# 按键可能当场击败敌人。立即结算击杀和掉落，避免同一帧暂停存档时少算一次。
func finish_action() -> void:
	if not fight.fallen.is_empty():
		_finish_step(0)

func _collect() -> void:
	if fight.fallen.is_empty():
		return
	is_dirty=true
	for z in fight.fallen:
		if z.stage==0 and z.kind=="pot" and not run.is_key:
			key_pos=z.pos
			set_goal(0)
			message("金钥匙掉了，走过去捡起来")
	fight.fallen.clear()

func _finish_step(dt: float) -> void:
	_collect()
	if fight.hero.hp>0:
		if room_id<0:
			zone=C.nearest_zone(fight.hero.pos)
			_events(dt)
			# 铃铛和草捆同样能击败敌人。
			_collect()
		_refresh_route(dt)
	_deal()

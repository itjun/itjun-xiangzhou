extends SceneTree

# 只向角色发方向、普攻、大招和互动，按真实的碰撞、波次、掉落条件走完全程。
const Town := preload("res://game/town.gd")
const Journey := preload("res://game/journey.gd")
const Adventure := preload("res://game/adventure.gd")
const C := preload("res://game/catalog.gd")
const Combat := preload("res://game/combat.gd")
const DT := 1.0/30.0
var game: Adventure
var town: Town
var checks := 0
var failures := 0
var dodge := Vector2.ZERO
var dodge_time := 0.0
var reached_wave := false

func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		printerr(label," at ",game.fight.hero.pos," hp ",game.fight.hero.hp," task ",game.objective()," time ",game.run.elapsed)
	return ok

func step(dir: Vector2) -> void:
	var f := game.fight
	if f.cooldown==0 and f.skill_time==0:
		for z in f.enemies:
			if z.is_awake and z.pos.distance_to(f.hero.pos)<game.run.hero().radius-15:
				f.cast()
				break
	game.update(DT,dir,true,false)
	while not game.run.growth.pending.is_empty():
		if not check(game.run.growth.choices.size()==3,"可挑选三张不同的卡"):
			break
		game.choose((game.run.hero_id+game.run.growth.defended.size())%3)
	f.sounds.clear()
	if game.wave==1:
		reached_wave=true

func walk(end: Vector2, name: String) -> bool:
	var f := game.fight
	var path := f.map.path(f.hero.pos,end)
	var last := f.hero.pos
	var wait := 0
	for n in 6200:
		if f.hero.hp<=0 or path.is_empty():
			break
		var motion := f.map.steer(f.hero.pos,path)
		step((motion/Combat.STRIDE/f.stride_length(DT,true,false)).limit_length())
		if f.hero.pos.distance_to(last)<0.01:
			wait+=1
			if wait>10:
				if game.interaction().get("action")=="cart":
					game.interact()
					wait=0
				else:
					break
		else:
			wait=0
		last=f.hero.pos
	return check(f.hero.pos.distance_to(end)<26 and f.hero.hp>0,"walk "+name+" to "+str(end))

func clear_fight(event: int) -> bool:
	var f := game.fight
	var home := C.zone(event)
	reached_wave=false
	dodge_time=0
	for n in 3600:
		if f.hero.hp<=0:
			break
		if event==0:
			if game.key_pos.is_finite() or game.run.is_key:
				return true
		elif game.stage<0:
			return check(event==11 or game.run.story in [0,1] or reached_wave,"second wave "+str(event))
		var p := f.hero.pos
		var move := Vector2.ZERO
		var nearest := INF
		var focus := p
		for z in f.enemies:
			if z.hp<=0 or not z.is_awake or z.stage!=event:
				continue
			var distance := p.distance_to(z.pos)
			if distance<nearest:
				nearest=distance
				focus=z.pos
			if z.windup<=0 or dodge_time>0:
				continue
			var danger: Vector2 = z.aim
			var is_line: bool = z.attack_kind in ["dash","rush"]
			if is_line:
				danger=Geometry2D.get_closest_point_to_segment(p,z.pos,z.aim)
			var radius := Combat.radius(z.attack_kind)
			if danger.distance_to(p)<radius+20:
				dodge=danger.direction_to(p)
				if is_line or dodge.is_zero_approx():
					dodge=z.face.orthogonal()
				if not f.map.can_see(p,p+dodge*175,f.map.BODY):
					dodge=-dodge
				dodge_time=0.58 if is_line else 0.87
				if z.windup<0.33 and dodge_time>0:
					f.dodge(dodge)
		if dodge_time>0:
			dodge_time-=DT
			move=dodge
		elif p.distance_to(home)>595:
			move=p.direction_to(home)
		elif nearest<INF and (nearest>305 or not f.map.can_see(p,focus)):
			move=p.direction_to(f.map.ahead(p,f.map.path(p,focus)))
		elif nearest<155:
			move=focus.direction_to(p)
		step(move)
	for z in f.enemies:
		if z.stage==event:
			printerr("remaining ",z.kind," ",z.pos," hp ",z.hp," awake ",z.is_awake," path ",f.map.path(z.pos,f.hero.pos).size())
	return check(false,"timeout or defeated at "+str(event))

func sample(id: int) -> void:
	var progress := Journey.new()
	progress.hero_id=id
	progress.growth.seed_value=386+id
	game=Adventure.new(town,progress)
	game.random.seed=844
	game.fight.rng.seed=604
	var f := game.fight
	for n in 11:
		step(Vector2.ZERO)
	check(f.dodge(Vector2.DOWN),"果园闪避")
	if not walk(C.door(0),"cottage"):
		return
	game.interact()
	if not check(game.room_id==0,"进果农小屋") or not walk(f.map.chest,"chest"):
		return
	game.interact()
	check(progress.growth.pending.is_empty() and progress.growth.choices.is_empty() and progress.growth.opened==[0],"宝箱只给物资")
	if not walk(f.map.front,"front"):
		return
	game.interact()
	if not check(game.room_id==-1,"回到果园") or not walk(C.zone(0),"market") or not clear_fight(0):
		return
	if not progress.is_key and not walk(game.key_pos,"key"):
		return
	check(progress.is_key and progress.growth.ranks.is_empty() and progress.growth.pending.is_empty(),"首站前保持初始能力")
	game.set_goal(7,false,true)
	if not walk(C.world(1061,521),"west") or not walk(C.world(1159,521),"east") or not walk(town.devices[7],"water"):
		return
	game.interact()
	if not check(game.stage==7,"开水车电箱") or not clear_fight(7):
		return
	var ranks := progress.growth.ranks.duplicate()
	check(progress.lights==[7] and progress.last==7 and progress.growth.pending.is_empty() and ranks.is_empty(),"电站不发卡")
	for i in 30:
		if f.hero.hp<=0:
			break
		f.invulnerable=0
		f.hurt(9999)
		if f.hero.hp>0:
			step(Vector2.ZERO)
	if not check(f.hero.hp==0,"模拟致命伤害"):
		return
	game.retry()
	check(progress.lights==[7] and progress.growth.ranks==ranks and progress.growth.opened==[0] and progress.growth.pending.is_empty(),"重试后保留点亮状态与卡片，不能重复开箱领卡")
	var next := game.fight
	check(next.hero.pos==C.zone(7) and next.hero.hp==progress.max_hp() and progress.retries==1,"从水车恢复")
	next.cast()
	next.cast()
	check(next.skill_time>0 and next.dodge(Vector2.RIGHT),"重试后可放大招和闪避")
	print("Sample ",progress.hero().name," L",progress.growth.defended.size()," ",ranks," restart at ",game.zone)

# 可选地把同一轮沿途的真实检查点写到指定的验收目录，供窗口复查和读档重放。
func capture(id: String, order: Array) -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]):
		return
	var path := args[0].path_join("%d%d%d-"%order+id+".json")
	var progress := game.run
	if not check(progress.save(path),"写入检查点 "+id):
		return
	var copy := Journey.new()
	check(copy.restore(Journey.read(path)) and copy.last==progress.last and copy.lights==progress.lights and copy.growth.snapshot()==progress.growth.snapshot(),"重读检查点 "+id)

func run_route(id: int, order: Array) -> void:
	var progress := Journey.new()
	progress.hero_id=id
	progress.growth.seed_value=347+id
	game=Adventure.new(town,progress)
	game.random.seed=127+id
	game.fight.rng.seed=710+id
	if not walk(C.zone(0),"market") or not clear_fight(0):
		return
	if not progress.is_key and not walk(game.key_pos,"key"):
		return
	if not check(progress.is_key and progress.last==0,"key checkpoint"):
		return
	capture("key",order)
	for station in order+[9]:
		game.set_goal(station)
		if not walk(town.devices[station],C.ZONES[station][0]):
			return
		game.interact()
		if not check(game.stage==station,"start "+str(station)) or not clear_fight(station):
			return
		if not check(progress.last==station,"checkpoint "+str(station)):
			return
		capture("fair" if station==9 else "light"+str(station),order)
		game.interact()
		check(game.stage<0,"cannot restart completed station")
	check(progress.is_fair and progress.lights==order,"fair and three lights")
	if not walk(C.zone(11),"station") or not clear_fight(11):
		return
	if not check(progress.is_boss and not progress.is_won,"boss checkpoint"):
		return
	capture("boss",order)
	if not walk(C.door(17),"hall"):
		return
	game.interact()
	if not check(game.room_id==17,"enter waiting room"):
		return
	if not walk(game.fight.map.side,"train"):
		return
	capture("train",order)
	game.interact()
	check(progress.is_won and progress.retries==0 and progress.growth.defended.is_empty() and progress.growth.ranks.is_empty(),"初始战力通关")
	print(progress.hero().name," ",order," → ",progress.kills," kills · ",int(progress.elapsed),"s · HP ",game.fight.hero.hp)

func story_route(story: int, seed_value: int) -> void:
	var progress := Journey.new()
	progress.story=story
	progress.hero_id=seed_value%4
	progress.growth.seed_value=seed_value
	game=Adventure.new(town,progress)
	game.random.seed=seed_value
	game.fight.rng.seed=seed_value
	var f := game.fight
	var name: String=game.plan.TITLES[story]
	for i in game.plan.points.size():
		game._refresh_route(0.5)
		var end := game.target()
		if not check(end==game.plan.points[i] and not game.is_blocked,name+" 精灵目标 "+str(i)):
			return
		for n in 8000:
			if f.hero.hp<=0 or f.hero.pos.distance_to(end)<32:
				break
			var motion := game.next_point-f.hero.pos
			step((motion/Combat.STRIDE/f.stride_length(DT,true,false)).limit_length())
		if not check(game.interaction().get("action")=="story" and f.hero.hp>0,name+" 跟随精灵抵达 "+str(i)+" 终点 "+str(end)):
			return
		game.interact()
		if game.stage>=0 and not clear_fight(game.stage):
			return
		if not progress.is_won:
			var copy := Journey.new()
			if not check(copy.restore(JSON.parse_string(JSON.stringify(progress.snapshot()))) and copy.chapter==i+1,name+" 中途恢复"):
				return
			var continued := Adventure.new(town,copy)
			check(continued.plan.towers==game.plan.towers and continued.fight.hero.pos==end and continued.target()==game.target(),name+" 续玩不改变路线")
	check(progress.is_won and progress.growth.ranks.is_empty() and progress.growth.defended.is_empty(),name+" 零守塔获胜")
	print(name," ",seed_value," ",progress.kills," kills, ",roundi(progress.elapsed),"s")

func _initialize() -> void:
	town=Town.new()
	for story in 4:
		for value in [711,928]:
			story_route(story,value)
	for id in [1,3]:
		sample(id)
	var orders := [[4,5,7],[5,7,4],[7,4,5],[5,4,7],[4,7,5],[7,5,4]]
	for i in orders.size():
		run_route(i%4,orders[i])
	print("Journey: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

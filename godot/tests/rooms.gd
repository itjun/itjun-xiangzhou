extends SceneTree

const Town := preload("res://game/town.gd")
const Game := preload("res://game/adventure.gd")
const Journey := preload("res://game/journey.gd")
const Combat := preload("res://game/combat.gd")
const C := preload("res://game/catalog.gd")
const DT := 1.0/60.0
var town: Town
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		printerr(label)
		failures+=1
	return ok

func walk(game: Game, end: Vector2, label: String) -> bool:
	var f := game.fight
	var route := f.map.path(f.hero.pos,end)
	for j in 660:
		if route.is_empty():
			break
		var delta := f.map.steer(f.hero.pos,route)
		if f.cooldown==0 and not f.enemies.is_empty():
			f.cast()
		game.update(DT,(delta/Combat.STRIDE/f.stride_length(DT,true,false)).limit_length(),true,false)
		while not game.run.growth.choices.is_empty():
			game.choose(0)
	return check(f.hero.pos.distance_to(end)<18,label+" 走不到 "+str(end)+" 停在 "+str(f.hero.pos))

func wait_for_door(game: Game) -> void:
	for j in 21:
		game.update(DT,Vector2.ZERO,false,false)

func check_room(id: int, who: int) -> void:
	var progress := Journey.new()
	progress.hero_id=who
	progress.growth.seed_value=300+id
	var game := Game.new(town,progress)
	var f := game.fight
	f.rng.seed=300+id
	f.hero.pos=C.door(id)
	wait_for_door(game)
	game.interact()
	var label: String = C.HEROES[who].name+" "+C.HOUSES[id][0]
	if not check(game.room_id==id,label+" 正门"):
		return
	check(f.map.free_at(f.hero.pos),label+" 进屋时有空位")
	check(f.hero.pos==f.map.front,label+" 在正门内出现")
	game.interact()
	check(game.room_id==id,label+" 连续按键不能立刻出门")
	if not walk(game,f.map.loot,label+"物资"):
		return
	wait_for_door(game)
	if id!=17:
		if id in [0,14] and f.hero.hp==f.hero.maximum:
			game.interact()
			check(game.run.supplies.is_empty(),label+" 满血保留")
			f.invulnerable=0
			f.hurt(12)
		game.interact()
		check(game.run.supplies==[id],label+" 取得物资")
		var shields := game.run.shields
		game.interact()
		check(game.run.supplies==[id] and game.run.shields==shields,label+" 不能重复领")
		if id==2:
			check(not town.gates.has("garden"),"庭院钥匙开门")
		if id==8:
			check(f.enemies.any(func(z):return z.kind=="pot"),"药房惊动铁锅怪")
		if id==15:
			check(f.hero.maximum==C.HEROES[who].hp+20,label+" 护甲补片")
	else:
		game.interact()
		check(not game.run.is_won,"首领前不能上车")
	if game.has_chest():
		check(f.map.chest.distance_to(f.map.loot)>115,label+"物资和宝箱不挤在一起")
		if not walk(game,f.map.chest,label+"宝箱"):
			return
		game.interact()
		check(game.run.growth.source()=="chest" and game.run.growth.opened==[id],label+"独立宝箱")
		game.choose(0)
		game.interact()
		check(game.run.growth.pending.is_empty(),label+"已开宝箱不能再开")
	if not walk(game,f.map.side,label+"侧门"):
		return
	game.interact()
	if not check(game.room_id==-1,label+" 从侧门出去"):
		return
	check(f.hero.pos==town.back_doors[id],label+" 侧门外坐标")
	wait_for_door(game)
	game.interact()
	if not check(game.room_id==id and f.hero.pos==f.map.side,label+" 从侧门返回"):
		return
	if not walk(game,f.map.front,label+"回正门"):
		return
	game.interact()
	check(game.room_id==-1 and f.hero.pos==C.door(id),label+" 正门返回")

func pursuit() -> void:
	var game := Game.new(town,Journey.new())
	var f := game.fight
	f.hero.pos=C.door(0)
	var intruder := f.spawn("runner",f.hero.pos+Vector2(67,20))
	wait_for_door(game)
	game.interact()
	check(game.room_id==0 and f.enemies.has(intruder),"门前追兵进屋")
	check(intruder.windup==0 and intruder.charge==0 and intruder.delay>1,"进屋打断门外冲刺")
	var inside := f.spawn("pot",f.map.loot)
	wait_for_door(game)
	game.interact()
	check(game.room_id==-1 and f.enemies.has(intruder),"近身追兵跟出门")
	wait_for_door(game)
	game.interact()
	check(game.room_id==0 and f.enemies.has(inside),"未清理的守卫留在房里")

func gates() -> void:
	var game := Game.new(town,Journey.new())
	for key in ["cart","latch"]:
		var p: Vector2 = town.movable[key]
		var a := p+Vector2(0,64)
		var b := p-Vector2(0,108)
		game.fight.hero.pos=a
		wait_for_door(game)
		check(not town.can_see(a,b) and town.slide(a,b-a)!=b,"关闭时挡路 "+key)
		game.interact()
		check(town.can_see(a,b) and town.slide(a,b-a).distance_to(b)<1,"打开后可通过 "+key)
	var saved := Journey.new()
	check(saved.restore(game.run.snapshot()),"新状态可恢复")
	game=Game.new(town,saved)
	check(town.gates.keys()==["garden"],"从记录点继续保留已开便道")
	game=Game.new(town,Journey.new())
	check(town.gates.size()==3,"新一局重置近道")

func _initialize() -> void:
	town=Town.new()
	for who in C.HEROES.size():
		for id in C.HOUSES.size():
			check_room(id,who)
	pursuit()
	gates()
	print("Rooms: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

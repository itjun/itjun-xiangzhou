extends SceneTree

const C := preload("res://game/catalog.gd")
const Journey := preload("res://game/journey.gd")
const Game := preload("res://game/adventure.gd")
const Town := preload("res://game/town.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr(label)

func files() -> void:
	# 每次单独建临时文件，绝不打开玩家的记录。
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley","json",true)
	var path := temp.get_path_absolute()
	temp.close()
	var run := Journey.new()
	run.hero_id=3
	run.is_key=true
	run.light(5)
	run.light(4)
	run.last=4
	run.supplies=[2,6,9,11,15]
	run.shields=2
	run.lanterns=1
	run.kills=80
	run.elapsed=210.25
	check(run.save(path),"写入测试存档")
	run.kills=81
	check(run.save(path),"更新已有存档")
	var loaded := Journey.new()
	check(loaded.restore(Journey.read(path)),"恢复存档")
	check(loaded.snapshot()==run.snapshot(),"所有进度字段无损")
	check(loaded.max_hp()==90 and loaded.cooldown()==6,"装备和电站不增加基础属性")
	for pair in [["version","1"],["hero",-1],["hero",1.5],["hero",4],["key",null],["key",false],
			["lights",[4,4]],["lights",[1]],["lights",[5,7]],["supplies",[17]],["supplies",[9,9]],
			["cart",2],["latch","yes"],["boss",true],["fair",true],["seconds",INF],["seconds","1"],
			["seconds",-1],["seconds",NAN],["shields",1000],["kills",-4],["lanterns",4],["checkpoint",5]]:
		var data := run.snapshot()
		data[pair[0]]=pair[1]
		check(not loaded.restore(data) and loaded.snapshot()==run.snapshot(),"拒绝坏字段 "+str(pair))
	run.is_won=true
	check(run.save(path) and not FileAccess.file_exists(path),"通关后只有测试存档被移除")
	check(run.record(path),"首个通关成绩")
	run.elapsed=347
	check(run.record(path) and Journey.read(path).seconds==210.25,"不覆盖更快的成绩")
	run.elapsed=184
	check(run.record(path) and Journey.read(path).seconds==184,"保留最快成绩")
	DirAccess.remove_absolute(path)

func advance(game: Game, frames: int) -> void:
	for j in frames:
		game.update(1.0/60.0,Vector2.ZERO,false,false)
		while not game.run.growth.choices.is_empty():
			game.choose(0)

func wave(town: Town) -> void:
	var game := Game.new(town,Journey.new())
	var f := game.fight
	f.hero.pos=town.devices[4]
	advance(game,36)
	game.interact()
	check(game.stage==-1 and game.goal_id==0,"钥匙到手前不能启动")
	f.hero.pos=C.zone(11)
	advance(game,2)
	check(game.stage==-1,"乐园未通电时首领不出现")
	game.run.is_key=true
	game.run.last=0
	f.hero.pos=town.devices[9]
	game.interact()
	check(game.stage==-1,"三站完成前不能启动乐园")
	f.hero.pos=town.devices[5]
	game.interact()
	check(game.wave==0 and game.stage==5 and game.remaining()==5,"开始第一波")
	advance(game,30)
	var enemy := f.enemies[-1]
	var pos := enemy.pos
	var time := enemy.delay
	f.hero.pos=town.devices[4]
	advance(game,81)
	check(game.is_paused_wave and enemy.pos==pos and enemy.delay==time,"离场后停在原位")
	game.interact()
	check(game.stage==5 and game.goal_id==5,"一次只开一座电站")
	f.hero.pos=town.devices[5]
	advance(game,5)
	check(not game.is_paused_wave and enemy.delay<time,"回来继续")
	for z in f.enemies:
		if z.stage==5:
			f.hit(z,1000)
	advance(game,5)
	check(game.rest>0 and game.run.lights.is_empty(),"第一波不点灯")
	var before := game.rest
	f.hero.pos=C.door(5)
	game.interact()
	advance(game,120)
	check(game.room_id==5 and game.rest==before,"进屋暂停波间计时")
	game.interact()
	f.hero.pos=town.devices[5]
	advance(game,175)
	check(game.wave==1 and game.remaining()==7 and game.run.lights.is_empty(),"第二波开始不提前领奖")
	for z in f.enemies:
		if z.stage==5:
			f.hit(z,1000)
	advance(game,2)
	check(game.stage==-1 and game.run.lights==[5] and game.run.last==5,"第二波结束点亮并存档")
	game.run.supplies.append(6)
	f.hero.pos=town.devices[7]
	game.interact()
	f.invulnerable=0
	f.hurt(400)
	check(f.hero.hp==0,"生命耗尽")
	game.retry()
	check(game.fight.hero.hp==game.run.max_hp() and game.fight.hero.pos==C.zone(5),"在上一站满血继续")
	check(game.stage==-1 and game.run.lights==[5] and game.run.is_key and game.run.supplies==[6],"重试保留已领奖励")
	game.fight.hero.pos=town.devices[7]
	advance(game,26)
	game.interact()
	check(game.stage==7 and game.wave==0 and game.remaining()==5,"未完成电站从头重试")

func mechanisms(town: Town) -> void:
	var game := Game.new(town,Journey.new())
	var f := game.fight
	var start: Vector2 = town.movable.hay1
	f.hero.pos=start+Vector2(-71,0)
	advance(game,23)
	f.hero.face=Vector2.RIGHT
	var pots := []
	for distance in [113,225,332]:
		pots.append(f.spawn("pot",start+Vector2(distance,0)))
	game.interact()
	advance(game,43)
	check(game.hay[1].cd>0 and game.hay[1].life>0,"草捆不能连续推")
	check(pots.all(func(z):return z.hp==0),"草捆击倒沿路三只铁锅怪")
	advance(game,215)
	check(game.hay[1].pos==start and game.hay[1].cd==0,"草捆归位")
	f.hero.pos=town.devices.bell
	var drum := f.spawn("drum",f.hero.pos+Vector2(137,86))
	advance(game,1)
	check(drum.freeze>1.9 and drum.hp<drum.maximum,"钟声打断鼓手")
	var hp := drum.hp
	advance(game,8)
	check(drum.hp==hp and game.cooldowns.bell>7,"金钟冷却")
	f.hero.pos=town.devices.valve+Vector2(0,60)
	var guard := f.spawn("door",f.hero.pos+Vector2(-120,0))
	var x := guard.pos.x
	game.interact()
	check(guard.expose>2 and guard.pos.x>x and guard.face.x>0,"水闸改变木门怪朝向")
	check(game.cooldowns.get("valve",0)>5,"水闸冷却")
	f.hero.pos=C.zone(6)+C.RUINS[2]
	game.interact()
	check(game.run.lanterns==0,"石灯不能跳步")
	for stone in C.RUINS:
		f.hero.pos=C.zone(6)+stone
		game.interact()
	check(game.run.lanterns==3 and game.run.shields==1,"遗迹依次点灯")
	game.interact()
	check(game.run.shields==1,"三盏石灯只领奖一次")

func _initialize() -> void:
	files()
	var town := Town.new()
	wave(town)
	mechanisms(town)
	print("Checkpoints: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

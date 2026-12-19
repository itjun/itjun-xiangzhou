extends SceneTree

const Journey := preload("res://game/journey.gd")
const Growth := preload("res://game/growth.gd")
const Game := preload("res://game/adventure.gd")
const C := preload("res://game/catalog.gd")
const Town := preload("res://game/town.gd")
var failures := 0
var checks := 0
var seen := {}

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr(label)

func pools(who: int) -> void:
	var is_valid := true
	var is_complete := true
	for sequence in 32:
		var j := Journey.new()
		j.hero_id=who
		var g := j.growth
		g.seed_value=sequence+82
		g.earn(3)
		is_valid=is_valid and g.level==2 and g.xp==0
		g.earn(10000)
		j.is_key=true
		for id in [4,5,7]:
			j.light(id)
			j.light(id)
		j.last=7
		for room in Growth.CHESTS:
			is_complete=is_complete and g.open_chest(room) and not g.open_chest(room)
		is_complete=is_complete and g.pending.size()==23 and g.level==15 and g.xp==0
		for index in 23:
			var is_full := sequence%2==0
			g.deal(who,is_full,0)
			var chosen := g.choices.duplicate()
			if chosen.size()!=3:
				is_valid=false
				break
			for card in chosen:
				var info: Array = Growth.CARDS[card]
				seen[card]=true
				if info[3] not in [-1,who] or info[2]!=g.source() or g.rank(card)>=info[4]:
					is_valid=false
				if chosen.count(card)!=1 or card=="tea" and is_full:
					is_valid=false
			if index==0 or index==14:
				is_valid=is_valid and Growth.CARDS[chosen[0]][3]==who
			g.deal(who,false,0)
			is_valid=is_valid and g.choices==chosen
			if sequence==0:
				var copy := Journey.new()
				check(copy.restore(j.snapshot()) and copy.growth.choices==chosen,"排队中的选择 %d/%d"%[who,index])
			is_valid=is_valid and g.take(-1)=="" and g.take(3)=="" and g.choices==chosen
			var k := (sequence+index)%3
			var before := g.rank(chosen[k])
			var key := g.take(k)
			is_valid=is_valid and key==chosen[k] and g.rank(key)==before+1 and g.take(k)==""
		is_complete=is_complete and g.pending.is_empty() and g.choices.is_empty() and Journey.new().restore(j.snapshot())
	check(is_valid,"三张不同、可用、有效、独立的奖励 "+str(who))
	check(is_complete,"满级、六箱和三站都能发完且不能重复领 "+str(who))

func restore(town: Town) -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_migration")
	var path := file.get_path_absolute()+".json"
	var original := Journey.new()
	original.hero_id=1
	original.is_key=true
	original.elapsed=189.73
	original.kills=77
	original.last=4
	original.lights=[5,7,4]
	original.supplies=[6,9]
	var old := original.snapshot()
	old.version=1
	old.erase("growth")
	check(Journey.write(path,old),"生成本作旧档副本")
	var bytes := FileAccess.get_file_as_bytes(path)
	var j := Journey.new()
	check(j.restore(Journey.read(path)) and j.growth.pending==["station:5","station:7","station:4"],"三站按原顺序补齐")
	check(j.hero_id==1 and j.is_key and j.kills==77 and j.supplies==[6,9] and j.last==4,"旧进度保留")
	check(j.cooldown()==9 and is_equal_approx(j.speed(),292*1.15),"固定加成没有重复计算")
	var game := Game.new(town,j)
	check(j.save(path) and FileAccess.get_file_as_bytes(path+".bak")==bytes,"改写前做 v1 备份")
	for i in 3:
		var before := j.growth.choices.duplicate()
		var resumed := Journey.new()
		check(resumed.restore(Journey.read(path)) and resumed.growth.choices==before,"选到一半退出不重抽")
		var r := Game.new(town,resumed)
		check(r.choose(1)==before[1] and r.run.save(path),"确认后保存结果")
		game=r
		j=r.run
	check(j.growth.pending.is_empty() and j.growth.ranks.size()==3,"三站只领三次")
	var restored := Journey.new()
	check(restored.restore(Journey.read(path)) and restored.growth.pending.is_empty(),"重开不补领")
	check(FileAccess.get_file_as_bytes(path+".bak")==bytes,"后续保存不覆盖备份")
	j.growth.earn(3)
	check(j.save(path),"弹卡前存档")
	restored=Journey.new()
	check(restored.restore(Journey.read(path)),"弹卡前恢复")
	game=Game.new(town,restored)
	check(game.run.growth.choices.size()==3,"恢复时重新展示待选牌")
	var saved := game.run.snapshot()
	game.choose(2)
	var safe := game.run.snapshot()
	for pair in [["level",0],["level",1.5],["xp",500],["seed",-1],["seed",INF],["choices",["heart"]],
			["pending",["level:2","level:2"]],["opened",[1]],["opened",[0,0]],["skip",2],["lessons",["a","a"]],
			["ranks",{"frost":4}],["ranks",{"fake":2}],["ranks",{"twin":1}],["choices",["boots","boots","swift"]]]:
		var bad := saved.duplicate(true)
		bad.growth[pair[0]]=pair[1]
		check(not game.run.restore(bad) and game.run.snapshot()==safe,"拒绝坏成长字段 "+str(pair[0]))
	# 用本作另一份旧档继续游戏时，也要留下对应原件，不能复用不同内容的备份。
	old.kills=89
	check(Journey.write(path,old) and j.restore(Journey.read(path)),"已有备份时再次放入本作另一份旧档")
	var new_bytes := FileAccess.get_file_as_bytes(path)
	check(j.save(path) and FileAccess.get_file_as_bytes(path+".bak")==bytes,"第一次的备份原样保留")
	check(Journey.exists(path+".bak.2") and FileAccess.get_file_as_bytes(path+".bak.2")==new_bytes,"第二份元数据不同的旧档有独立的原件")
	for name in [path,path+".bak",path+".bak.2"]:
		if Journey.exists(name):
			DirAccess.remove_absolute(name)

func pause_and_retry(town: Town) -> void:
	var game := Game.new(town,Journey.new())
	var f := game.fight
	f.cast()
	f.cooldown=2.4
	f._fire()
	var enemy := f.enemies[0]
	enemy.windup=1.0
	game.run.growth.earn(3+5)
	game._deal()
	for i in 80:
		game.update(0.1,Vector2.LEFT,true,true)
	check(f.cooldown==2.4 and f.time==0 and game.run.elapsed==0 and enemy.windup==1,"弹卡冻结冷却、敌人和计时")
	check(not f.is_aiming and f.shots.size()==1 and f.shots[0].age==0,"弹卡中断预览并冻结投射物")
	var first := game.choose(0)
	check(first!="" and game.run.growth.pending==["level:3"] and game.run.growth.choices.size()==3,"连续升级排队")
	game.choose(2)
	check(game.choose(0)=="" and game.run.growth.pending.is_empty(),"最后一张不能重复确认")
	game.run.growth.open_chest(0)
	game.run.growth.choices=["bubble","feather","stone"]
	game.choose(0)
	f.invulnerable=0
	f.hurt(5)
	check(game.run.shields==0 and f.hero.hp==f.hero.maximum,"护盾只挡一次")
	game.run.growth.is_skipped=true
	var before := game.run.growth.snapshot()
	f.invulnerable=0
	f.hurt(1000)
	game.retry()
	check(game.run.growth.snapshot()==before and game.run.shields==0 and not game.has_chest(),"失败保留等级、技能、教学和道具消耗")
	check(game.run.growth.opened==[0] and not game.run.growth.open_chest(0),"重试后宝箱不会刷新")
	game.run.growth.open_chest(3)
	game.run.growth.choices=["tea","feather","mint"]
	game.choose(0)
	check(game.run.shields==1,"弹卡后重开满血，原有暖心茶可换盾")
	game.run.growth.open_chest(4)
	game.run.growth.choices=["apple","feather","mint"]
	var hp := game.fight.hero.hp
	game.choose(0)
	check(game.fight.hero.maximum==hp+8 and game.fight.hero.hp==hp+8,"金苹果立即生效")
	game.run.growth.ranks.revive=1
	game.fight.invulnerable=0
	game.run.shields=0
	game.fight.hurt(1000)
	check(game.fight.hero.hp==ceili((hp+8)/2.0) and game.run.growth.is_revived,"花开不败触发一次")
	game.retry()
	game.fight.invulnerable=0
	game.fight.hurt(1000)
	check(game.fight.hero.hp==0,"重试不能补发复活")

func chests(town: Town) -> void:
	for who in 4:
		var j := Journey.new()
		j.hero_id=who
		var game := Game.new(town,j)
		for room in C.HOUSES.size():
			game.fight.hero.pos=C.door(room)
			game.transition=0
			game.interact()
			var is_treasure := room in Growth.CHESTS
			check(game.room_id==room and game.has_chest()==is_treasure and game.fight.map.chest.is_finite()==is_treasure,"进屋检查金星 %d/%d"%[who,room])
			if is_treasure:
				var at: Vector2=game.fight.map.chest
				game.transition=0
				game.fight.hero.pos=at
				check(game.interaction().get("action")=="chest","宝箱能互动 %d"%room)
				game.interact()
				game.interact()
				check(not game.has_chest() and j.growth.pending.size()==1 and j.growth.choices.size()==3 and room not in j.supplies,"开盖熄灯，连按只给一次，物资仍在")
				var mid := Journey.new()
				check(mid.restore(j.snapshot()) and not mid.growth.has_sealed_chest(room) and mid.growth.choices==j.growth.choices,"选卡前读档不重开")
				check(game.choose(0)!="" and game.interaction().get("action")!="chest","领卡后原处不能再领")
				var restored := Journey.new()
				check(restored.restore(j.snapshot()) and not restored.growth.has_sealed_chest(room),"重启读档保持开盖")
				game=Game.new(town,restored)
				j=restored
				game.fight.hero.pos=C.door(room)
				game.transition=0
				game.interact()
				check(game.room_id==room and game.fight.map.chest==at and not game.has_chest(),"回到同一间房，箱体仍在原处")
			game.fight.hero.pos=game.fight.map.front
			game.transition=0
			game.interact()
			check(game.room_id==-1,"正门可原路返回")
		check(j.growth.opened==Growth.CHESTS and j.growth.pending.is_empty(),"六个宝箱全部领取")
		check(Journey.new().growth.has_sealed_chest(0),"重新出发独立于上次宝箱进度")

func healing(town: Town) -> void:
	var j := Journey.new()
	j.hero_id=1
	j.supplies=[15]
	j.growth.ranks={"heart":3,"apple":6}
	var game := Game.new(town,j)
	var hero := game.fight.hero
	check(hero.maximum==244,"最大生命组合生效")
	game.room_id=14
	hero.hp=1
	game._loot()
	check(hero.hp==244 and 14 in j.supplies,"热汤能补满超过 200 点的生命")
	game.room_id=-1
	hero.hp=1
	game.stage=9
	game.wave=1
	game._finish_wave()
	check(hero.hp==244 and j.is_fair,"乐园通电后的恢复也按当前上限计算")

func _initialize() -> void:
	var town := Town.new()
	for who in 4:
		pools(who)
	check(seen.size()==35 and Growth.CARDS.size()==35,"35 张都可以抽到")
	restore(town)
	pause_and_retry(town)
	healing(town)
	chests(town)
	print("Growth: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)


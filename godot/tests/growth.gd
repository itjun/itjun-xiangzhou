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
	for sequence in 32:
		var j := Journey.new()
		j.hero_id=who
		var g := j.growth
		g.seed_value=sequence+82
		j.is_key=true
		for id in C.STATIONS:
			j.light(id)
			j.light(id)
		j.last=7
		for room in Growth.CHESTS:
			check(g.open_chest(room) and not g.open_chest(room),"同一房屋只领一次")
		check(g.pending.is_empty() and g.choices.is_empty(),"电站和室内箱不发卡")
		var count := [0,0,0]
		for index in Growth.TOWER_COUNT:
			count[g.kind(index)]+=1
			check(g.award(index,who) and not g.award(index,who),"守塔只领一次")
			var chosen := g.choices.duplicate()
			check(chosen.size()==3,"三张卡")
			for card in chosen:
				var info: Array=Growth.CARDS[card]
				seen[card]=true
				check(info[3]==who and info[2]==g.source() and g.rank(card)<info[4] and chosen.count(card)==1,"角色、塔和上限 "+card)
			g.deal(who)
			check(g.choices==chosen,"不可重抽")
			if sequence==0:
				var copy := Journey.new()
				check(copy.restore(j.snapshot()) and copy.growth.choices==chosen,"保存选卡 "+str(index))
			check(g.take(-1)=="" and g.take(3)=="" and g.choices==chosen,"无效选择不会领取")
			var k := (sequence+index)%3
			var before := g.rank(chosen[k])
			var key := g.take(k)
			check(key==chosen[k] and g.rank(key)==before+1 and g.take(k)=="" and not g.award(index,who),"确认后不能再领")
		check(count==[6,6,6] and g.pending.is_empty() and Journey.new().restore(j.snapshot()),"十八座塔全部领完")

func difficulty(town: Town) -> void:
	var j := Journey.new()
	var g := j.growth
	var f := Game.new(town,j).fight
	var first := f.spawn("walker",C.orchard_start())
	check(first.hp==68 and first.power==10,"空卡保留小怪基础数值")
	var last := first.hp
	for i in Growth.TOWER_COUNT:
		check(g.award(i,0) and g.learned()==i and g.enemy_hp(68)==last,"等选卡时难度不涨")
		g.take(0)
		var enemy := f.spawn("walker",C.orchard_start())
		check(g.learned()==i+1 and enemy.hp>last and enemy.hp<=99,"每次选卡只小幅增强新怪")
		check(enemy.power==10+(i+1)/9,"九张卡后提升一点攻击")
		check(first.hp==68 and first.maximum==68 and first.power==10,"旧怪不回满，也不突然变强")
		last=enemy.hp
		var added := 0
		for batch in 24:
			added+=g.extra_enemies(3,batch)
		check(added==i+1 and added<=18,"三人小队平均增援最多四分之一")
	check(g.enemy_hp(100)==145 and g.extra_enemies(8)==2,"满卡成长封顶")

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
	check(j.restore(Journey.read(path)) and j.growth.pending.is_empty(),"旧版电站不补卡")
	check(j.hero_id==1 and j.is_key and j.kills==77 and j.supplies==[6,9] and j.last==4,"旧进度保留")
	check(j.cooldown()==C.HEROES[1].cd and is_equal_approx(j.speed(),292),"旧档按初始能力出发")
	var game := Game.new(town,j)
	check(j.save(path) and FileAccess.get_file_as_bytes(path+".bak")==bytes,"改写前做 v1 备份")
	j.growth.award(0,1)
	check(j.save(path),"弹卡前存档")
	var restored := Journey.new()
	check(restored.restore(Journey.read(path)),"弹卡前恢复")
	game=Game.new(town,restored)
	check(game.run.growth.choices.size()==3,"恢复时重新展示待选牌")
	var saved := game.run.snapshot()
	game.choose(2)
	var safe := game.run.snapshot()
	for pair in [["broken",[0,0]],["broken",[-1]],["defended",[0,0]],["defended",[Growth.TOWER_COUNT]],["seed",-1],["seed",INF],["choices",["heart"]],
			["pending",[0,0]],["opened",[1]],["opened",[0,0]],["skip",2],["lessons",["a","a"]],
			["ranks",{"dad_frost":4}],["ranks",{"fake":2}],["ranks",{"little_twin":1}],["choices",["dad_boots","dad_boots","dad_swift"]]]:
		var bad := saved.duplicate(true)
		bad.growth[pair[0]]=pair[1]
		check(not game.run.restore(bad) and game.run.snapshot()==safe,"拒绝坏成长字段 "+str(pair[0]))
	for pair in [["story",9],["camp",3],["chapter",20],["camp","1"]]:
		var bad := saved.duplicate(true)
		bad[pair[0]]=pair[1]
		check(not game.run.restore(bad) and game.run.snapshot()==safe,"拒绝坏路线字段 "+str(pair[0]))
	old.version=2
	old.growth={"seed":488,"level":2,"xp":0,"opened":[0],"skip":false,"lessons":[],"ranks":{"focus":1},"pending":["station:5","station:7","station:4","chest:0"],"choices":[],"revived":false}
	check(Journey.write(path,old) and j.restore(Journey.read(path)),"打开另一份本作旧档")
	check(j.growth.ranks.is_empty() and j.growth.pending.is_empty() and j.growth.opened==[0],"旧版排队的卡不带入新局")
	var new_bytes := FileAccess.get_file_as_bytes(path)
	check(j.save(path) and FileAccess.get_file_as_bytes(path+".bak")==bytes,"第一次的备份原样保留")
	check(Journey.exists(path+".bak.2") and FileAccess.get_file_as_bytes(path+".bak.2")==new_bytes,"另一份旧档有独立的原件")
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
	game.run.growth.award(0,0)
	game._deal()
	for i in 80:
		game.update(0.1,Vector2.LEFT,true,true)
	check(f.cooldown==2.4 and f.time==0 and game.run.elapsed==0 and enemy.windup==1,"弹卡冻结冷却、敌人和计时")
	check(not f.is_aiming and f.shots.size()==1 and f.shots[0].age==0,"弹卡中断预览并冻结投射物")
	var first := game.choose(0)
	check(first!="" and game.choose(0)=="" and game.run.growth.pending.is_empty(),"最后一张不能重复确认")
	game.run.growth.open_chest(0)
	game.run.shields=1
	f.invulnerable=0
	f.hurt(5)
	check(game.run.shields==0 and f.hero.hp==f.hero.maximum,"护盾只挡一次")
	game.run.growth.is_skipped=true
	# 第一张可能是雷光之心。复活按强化后的生命上限结算。
	game.run.growth.ranks["sister_revive"]=1
	var half := ceili(f.hero.maximum/2.0)
	f.invulnerable=0
	f.hurt(1000)
	check(f.hero.hp==half and game.run.growth.is_revived,"倒下恢复半血")
	var before := game.run.growth.snapshot()
	game.retry()
	check(game.run.growth.snapshot()==before and game.run.shields==0 and not game.has_chest(),"重试保留技能、教学和道具消耗")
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
				check(not game.has_chest() and j.growth.pending.is_empty() and j.growth.choices.is_empty() and room not in j.supplies,"开盖熄灯，连按只给一次，物资仍在")
				check(j.shields==j.growth.opened.size() and j.growth.ranks.is_empty(),"满血只拿一层盾")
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
	j.growth.ranks={"dad_heart":2}
	var game := Game.new(town,j)
	var hero := game.fight.hero
	check(hero.maximum==180,"最大生命组合生效")
	game.room_id=14
	hero.hp=1
	game._loot()
	check(hero.hp==180 and 14 in j.supplies,"热汤按新上限补满")
	game.room_id=-1
	hero.hp=1
	game.stage=9
	game.wave=1
	game._finish_wave()
	check(hero.hp==180 and j.is_fair,"乐园通电后的恢复也按当前上限计算")

func _initialize() -> void:
	const Trip := preload("res://game/expedition/valley_run.gd")
	var run := Trip.new()
	run.begin_chapter(true)
	for amount in [4,5,5,6,6,7,7,8]:
		check(run.kit.star_next()==amount,"星光阈值 "+str(amount))
		run.gain_starlight(amount,run.outside)
		check(run.card_sets.size()==3 and run.kit.starlight==0,"升级后手选")
		run.choose(0)
	check(run.kit.unlocked_weapons.size()==1,"第一章多探索也保留工坊解锁时机")
	run.kit.store("修理包")
	run.kit.store("糯米饭")
	run.kit.grant("扩散")
	for id in [4,5,6,7,8]:
		run.kit.grant(Trip.Kit.RELICS[id])
	for chapter in range(1,5):
		run.tale.remember(run.kit,run.outside,100.0,20,0)
		var next := Trip.new(chapter,0,true,1,run.town)
		next.begin_chapter(true,run.tale.past)
		check(next.kit.ranks==run.kit.ranks and next.kit.upgrade=="扩散" and next.kit.mastery==8,"成长不重置")
		check(next.kit.pocket=="修理包" and next.kit.reserve=="糯米饭" and next.kit.relics==run.kit.relics and next.kit.unlocked_weapons==[0,1],"五遗物与双口袋")
		run=next
	run.pending_cards.append("relic")
	run._show_cards()
	var chosen: String=run.card_sets[0][0]
	run.choose(0)
	check(run.prize=="replace" and run.card_sets.size()==6,"遗物已满，可预览五件或保留")
	run.choose(4)
	check(run.kit.relics.size()==5 and run.kit.relics[4]==chosen,"指定替换第五件")
	for id in Trip.Indoor.TREASURE:
		run._enter_house(id,false)
		check(run.room.chest.is_finite() and not run.room.path(run.room.front,run.room.chest).is_empty(),"屋内成长箱可到达 "+str(id))
		run.position_inside=run.room.chest
		run.interact()
		check(id in run.opened and "room"+str(id) in run.treasures,"成长箱奖励 "+str(id))
		run._exit_house(false)
		while not run.card_sets.is_empty():
			run.choose(0)
	run.kit.use_first()
	check(run.kit.pocket=="糯米饭" and run.kit.reserve=="","第二格补位")
	var town := Town.new()
	for who in 4:
		pools(who)
	check(seen.size()==96 and Growth.CARDS.size()==96,"96 张都可以抽到")
	difficulty(town)
	restore(town)
	pause_and_retry(town)
	healing(town)
	chests(town)
	print("Growth: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

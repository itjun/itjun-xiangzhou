extends SceneTree

const Town := preload("res://game/town.gd")
const Game := preload("res://game/adventure.gd")
const Journey := preload("res://game/journey.gd")
const Stories := preload("res://game/stories.gd")
const Growth := preload("res://game/growth.gd")
const C := preload("res://game/catalog.gd")
const DT := 1.0/30
var town: Town
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24:
			printerr(label)

func routes() -> void:
	for story in 5:
		var paths := {}
		var backtracks := 0
		for value in 16:
			var j := Journey.new()
			j.story=story
			j.growth.seed_value=value
			var game := Game.new(town,j)
			var plan := game.plan
			paths[hash(plan.routes)]=true
			var label := "故事 %d 种子 %d "%[story,value]
			check(plan.points.size()==Stories.TASKS[story].size() and plan.zones[-1]==[2,5,8,9,11][story],label+"固定终点")
			check(plan.towers.size()==Growth.TOWER_COUNT and j.growth.kind(0)==0,label+"塔数量和第一座生存塔")
			var districts := {}
			for p in plan.towers:
				districts[C.nearest_zone(p)]=true
			check(districts.size()==12,label+"全镇每个街区都有挑战")
			var attack := 1 if j.growth.kind(1)==1 else 2
			check(j.growth.kind(attack)==1 and C.nearest_zone(plan.towers[attack])==1 and plan.towers[attack].distance_to(C.orchard_start())<=2250,label+"果园有攻击塔")
			var saved := Journey.new()
			check(saved.restore(j.snapshot()) and Game.new(town,saved).plan.towers==plan.towers,label+"续局原处找塔")
			game.mark_tower(attack)
			game._refresh_route(0)
			check(game.is_marked and game.target()==plan.towers[attack] and game.target_name()=="攻击塔" and not game.is_blocked,label+"能单独导航到塔")
			var visited := {}
			for i in plan.routes.size():
				var path := plan.routes[i]
				check(path.size()>3 and path[-1].distance_to(plan.points[i])<45,label+"连续路线 "+str(i))
				for k in path.size():
					if k>1 and k<path.size()-2 and visited.has(path[k]):
						backtracks+=1
					visited[path[k]]=true
			for p in plan.towers+plan.supplies:
				check(town.free_at(p,Vector2(43,31)) and not town.near_steps(p),label+"箱子位于空地 "+str(p))
			for p in plan.towers:
				check(plan.towers.count(p)==1 and not town.path(p,C.orchard_start()).is_empty(),label+"守护塔可达")
			for p in game.crates:
				check(not town.near_steps(p),label+"木箱不压台阶")
		print(Stories.TITLES[story]," distinct routes ",paths.size()," repeated tiles ",backtracks)
		check(backtracks==0,"推荐路线中段不折返")
		check(paths.size()>=6,"不同种子给出不同路线")

func opening(game: Game, i: int) -> void:
	var f := game.fight
	f.hero.pos=game.plan.towers[i]+Vector2(0,20)
	game.transition=0
	game.update(DT,Vector2.ZERO,false,false)
	game.update(DT,Vector2.ZERO,true,false)
	check(f.guard.index==i and f.guard.hp>0,"攻击只唤醒身边的塔")
	check(f.guard.left>Growth.SECONDS[game.run.growth.kind(i)]-0.1 and game.run.growth.choices.is_empty(),"开始守塔不发卡")

func failure_cases() -> void:
	var run := Journey.new()
	run.growth.seed_value=224
	var game := Game.new(town,run)
	var f := game.fight
	game.transition=0
	f.hero.hp-=45
	f.hero.pos=game.plan.supplies[0]
	game.update(DT,Vector2.ZERO,true,false)
	check(run.growth.broken==[0] and f.hero.hp==f.hero.maximum-15 and run.growth.choices.is_empty(),"攻击木箱只回血")
	var copy := Journey.new()
	check(copy.restore(run.snapshot()) and copy.growth.broken==[0],"已经吃掉的补给不会重发")
	f.hero.pos=game.plan.towers[0]
	game.update(DT,Vector2.ZERO,true,false)
	check(not f.guard.active(),"按住攻击路过不会误开塔")
	game.mark_tower(0)
	opening(game,0)
	check(not game.is_marked and game.tower_goal==-1,"开塔后取消临时标记")
	check(f.guard.progress()<0.01 and "20 秒" in game.objective(),"起点只有一小段光圈，保留秒数")
	var left := f.guard.left
	var progress := f.guard.progress()
	f.hero.pos=town.safe(f.guard.center+Vector2(650,0))
	for frame in 120:
		game.update(DT,Vector2.ZERO,false,false)
	check(f.guard.active() and is_equal_approx(f.guard.left,left) and f.guard.progress()==progress,"离圈不足五秒暂停")
	f.hero.pos=f.guard.center
	game.update(DT,Vector2.ZERO,false,false)
	check(f.guard.outside==0 and f.guard.left<left,"回到光圈继续")
	f.hero.pos=town.safe(f.guard.center+Vector2(660,0))
	for frame in 152:
		game.update(DT,Vector2.ZERO,false,false)
	check(not f.guard.active() and f.guard.result=="abandoned" and run.growth.pending.is_empty(),"五秒后放弃无卡")
	check(not f.enemies.any(func(z):return z.stage< -1),"放弃清掉挑战怪")
	game.cooldowns.clear()
	opening(game,0)
	f.invulnerable=50
	for frame in 650:
		if not f.guard.active():
			break
		game.update(DT,Vector2.ZERO,false,false)
	check(f.guard.hp==0 and f.guard.result=="fallen" and run.growth.defended.is_empty(),"不打追兵会被拆塔，失败不发卡")
	game.cooldowns.clear()
	opening(game,0)
	f.invulnerable=0
	f.hurt(999)
	game.retry()
	check(not game.fight.guard.active() and run.growth.defended.is_empty() and game.plan.towers[0]==f.guard.center,"倒下重试保留原塔")
	game.fight.hero.hp=30
	for i in 1000:
		var z := game.fight.spawn("walker",game.fight.hero.pos)
		game.fight.hit(z,999)
	game.finish_action()
	check(game.fight.hero.hp==30,"普通击杀不能代替路边补给")
	check(run.kills>=1000 and run.growth.ranks.is_empty() and run.growth.choices.is_empty() and run.growth.pending.is_empty(),"击杀一千只也不弹卡")

func guard_route(who: int) -> void:
	var run := Journey.new()
	run.growth.seed_value=99
	run.hero_id=who
	var game := Game.new(town,run)
	var f := game.fight
	f.rng.seed=599
	var total := 0
	for kind in 3:
		var index := 0
		while run.growth.kind(index)!=kind:
			index+=1
		opening(game,index)
		var start := run.elapsed
		var halfway := 0.0
		var tag: String= C.HEROES[who].name+Growth.TITLES[kind]
		for tick in (Growth.SECONDS[kind]+1)*30:
			if not f.guard.active() or f.hero.hp<=0:
				break
			if f.cooldown<=0 and f.skill_time<=0 and f.enemies.size()>=3:
				f.cast()
			game.update(DT,Vector2.ZERO,true,false)
			if tick==Growth.SECONDS[kind]*15:
				halfway=f.guard.progress()
			f.sounds.clear()
		print(tag," tower ",f.guard.hp," player ",f.hero.hp," kills ",run.kills-total)
		total=run.kills
		if f.guard.result!="defended":
			check(kind==2,tag+"练习挑战应可守住")
			break
		check(absf(run.elapsed-start-Growth.SECONDS[kind])<0.1,tag+"守满时长")
		check(absf(halfway-0.5)<0.01 and f.guard.progress()==1.0,tag+"守到一半转半圈，转完才成功")
		check(run.growth.choices.size()==3 and run.growth.source()==Growth.TYPES[kind],tag+"三选一")
		var copy := Journey.new()
		check(copy.restore(JSON.parse_string(JSON.stringify(run.snapshot()))) and copy.growth.choices==run.growth.choices,tag+"存档不重抽")
		var saved := Game.new(town,copy)
		check(saved.fight.hero.pos==game.plan.towers[index],tag+"接着从塔边出发")
		check(game.choose(0)!="" and game.choose(0)=="",tag+"成功一次只拿一张")
		game.update(DT,Vector2.ZERO,false,false)
		game.update(DT,Vector2.ZERO,true,false)
		check(not f.guard.active() and game.nearby_tower(210)<0,tag+"已领不能再开")
		f.heal(run.max_hp())

func _initialize() -> void:
	town=Town.new()
	routes()
	failure_cases()
	for who in 4:
		guard_route(who)
	print("Guardians: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

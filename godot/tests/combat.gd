extends SceneTree

const C := preload("res://game/catalog.gd")
const Journey := preload("res://game/journey.gd")
const Terrain := preload("res://game/terrain.gd")
const Combat := preload("res://game/combat.gd")
const Actor := preload("res://game/actor.gd")
const DT := 1.0/60
const ORIGIN := Vector2(700,600)
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr(label)

func arena(id: int) -> Combat:
	var map := Terrain.new()
	map.start(Vector2(1700,1200),Vector2(20,20))
	var run := Journey.new()
	run.hero_id=id
	var f := Combat.new(run,map,ORIGIN)
	f.rng.seed=72
	return f

func skills(id: int) -> void:
	var f := arena(id)
	var info := f.run.hero()
	var name: String = info.name
	for j in 8:
		var direction := Vector2.DOWN.rotated(j*PI/4)
		f.update(DT,direction,false,false)
		check(f.hero.is_walking and direction.dot(f.hero.face)>0.96,name+" 八向跑动 "+str(j))
		check(int(f.hero.frame()/4)==mini(j,8-j),name+" 朝向 "+str(j))
	f.cast()
	check(f.is_aiming and f.cooldown==0 and f.skill_time==0,name+" 首次只预览")
	f.cancel()
	check(not f.is_aiming and f.cooldown==0,name+" 取消不消耗")
	var edge: Actor=f.spawn("pot",ORIGIN)
	var other: Actor=f.spawn("pot",ORIGIN)
	edge.pos=f.hero.pos+Vector2.LEFT*(info.radius-1)
	other.pos=f.hero.pos+Vector2.RIGHT*(info.radius+1)
	edge.speed=0
	other.speed=0
	f.cast()
	check(f.magic.direction.dot(Vector2.LEFT)>0.99,name+" 预览朝可见目标")
	f.cast()
	check(f.cooldown==info.cd and f.skill_time==info.duration,name+" 释放后计时")
	var start := f.magic.origin
	f.cast()
	check(not f.is_aiming and f.cooldown==info.cd,name+" 冷却期不能连放")
	for j in ceili(info.duration*60)+2:
		f.update(DT,Vector2.RIGHT if j<34 else Vector2.ZERO,false,false)
		if id==1 and j==39:
			check(edge.freeze>1.8 and edge.freeze<=2,"末排冰棱命中时冻结两秒")
	check(f.skill_time==0 and f.magic.origin==start,name+" 招式位置不跟着脚底走")
	if id!=3:
		check(edge.hp<edge.maximum and other.hp==other.maximum,name+" 打到预览边界内敌人，不伤背后目标")
	match id:
		0: check(f.magic.victims.size()==1 and edge.maximum-edge.hp==98,"飞来骨逐个标记")
		1: check(edge.maximum-edge.hp==112,"冰棱重叠只各算一次伤害")
		2: check(f.magic.points.size()==5 and edge.hp==0,"花海连爆")
		3:
			check(f.magic.rays.size()==3 and f.magic.next_event==3 and edge.maximum-edge.hp==32,"首轮三道风刃只命中边界内的追兵一次")
			check(other.maximum-other.hp==64,"向右跑动后，两轮风刃找到了新进入范围的追兵")
	f.enemies.clear()
	f.run.lights=[5]
	check(f.run.cooldown()==info.cd,name+" 钟楼不改冷却")
	f.run.lights.append(4)
	check(is_equal_approx(f.run.speed(),info.speed),name+" 风车不改速度")
	f.run.lights.append(7)
	f.update(DT,Vector2.ZERO,true,false)
	check(f.shots.size()==1 and f.shots[0].left==(2 if id in [0,3] else 1),name+" 水车不改穿透")

func shots() -> void:
	for id in 4:
		var f := arena(id)
		f.map.obstacle(Rect2(771,410,30,360))
		var covered := f.spawn("pot",Vector2(855,610))
		covered.speed=0
		var open := f.spawn("pot",Vector2(476,610))
		open.speed=0
		for j in 91:
			f.update(DT,Vector2.ZERO,j==0,false)
		var times := 2 if id==0 else 1
		check(open.maximum-open.hp==f.hero.power*times+(12 if id==0 else 0),"追踪和回程命中 "+str(id))
		check(covered.hp==covered.maximum,"隔墙敌人不受伤 "+str(id))
		f.enemies.erase(open)
		f.hero.face=Vector2.RIGHT
		for j in 46:
			f.update(DT,Vector2.ZERO,j==0,false)
		check(covered.hp==covered.maximum,"朝墙发射不穿墙 "+str(id))
	var f := arena(0)
	var door := f.spawn("door",Vector2(891,611))
	f.hit(door,40)
	check(door.maximum-door.hp==10,"正面木盾")
	f.shock(ORIGIN,450,Vector2(95,0),10,2)
	f.hit(door,40)
	check(door.maximum-door.hp==60 and door.expose>0 and door.face.x>0,"水闸转向破盾")
	f.invulnerable=0
	f.run.shields=1
	f.hurt(12)
	f.hurt(12)
	check(f.run.shields==0 and f.hero.hp==f.hero.maximum,"护盾和受击保护")

func threats() -> void:
	var f := arena(1)
	f.invulnerable=0
	var runner := f.spawn("runner",ORIGIN+Vector2.LEFT*190)
	f.map.obstacle(Rect2(782,584,61,190))
	runner.delay=0
	f.update(DT,Vector2.ZERO,false,false)
	check(runner.attack_kind=="dash" and runner.aim.x<766 and f.map.free_at(runner.aim),"冲刺红线停在墙前")
	var target := runner.aim
	for j in 96:
		f.update(DT,Vector2.ZERO,false,false)
	check(f.hero.hp==130 and runner.pos.distance_to(target)<1,"冲刺止于红线并只伤一次")
	f=arena(2)
	f.invulnerable=0
	var boss := f.spawn("boss",ORIGIN+Vector2.RIGHT*117,11)
	boss.delay=0
	f.update(DT,Vector2.ZERO,false,false)
	check(boss.attack_kind=="stomp" and boss.windup>1,"先预警再跺脚")
	f.hit(boss,100)
	check(boss.maximum-boss.hp==63,"首领冲锋前减伤")
	f.hit(boss,boss.maximum/2,true)
	f.update(DT,Vector2.ZERO,false,false)
	check(f.enemies.size()==3 and f.enemies[1].stage==11,"半血召唤两只追兵")
	f.hit(boss,55)
	for j in 77:
		f.update(DT,Vector2.ZERO,false,false)
	check(boss.attack_kind=="echo" and f.enemies.size()==3,"二次预警且只召唤一次")
	for j in 115:
		f.update(DT,Vector2.ZERO,false,false)
	check(boss.attack_kind=="rush" and boss.windup>0,"跺脚后冲锋")
	for j in 105:
		f.update(DT,Vector2.ZERO,false,false)
	check(boss.expose>2.4 and boss.expose<=3.0,"冲锋后喘息")
	var before := boss.hp
	f.hit(boss,100)
	check(before-boss.hp==165,"趁喘息反击")
	f=arena(1)
	var canal := Rect2(512,432,340,81)
	f.map.obstacle(canal)
	f.map.channels[canal]=true
	var frog := f.spawn("frog",ORIGIN-Vector2(0,225))
	frog.delay=0
	f.update(DT,Vector2.ZERO,false,false)
	check(frog.windup>0 and not f.map.can_see(frog.pos,ORIGIN),"青蛙可以越渠，普攻不能")
	for j in 75:
		f.update(DT,Vector2.RIGHT,false,false)
	check(frog.pos.distance_to(ORIGIN)<12 and f.hero.hp==140,"跳向预警位置，可以躲开")

func _initialize() -> void:
	for id in 4:
		skills(id)
	shots()
	threats()
	print("Combat: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

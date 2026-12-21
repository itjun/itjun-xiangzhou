extends SceneTree

const C := preload("res://game/catalog.gd")
const Journey := preload("res://game/journey.gd")
const Terrain := preload("res://game/terrain.gd")
const Combat := preload("res://game/combat.gd")
const Actor := preload("res://game/actor.gd")
const Town := preload("res://game/town.gd")
const P := Vector2(700,600)
const DT := 1.0/60.0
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
	var f := Combat.new(run,map,P)
	f.rng.seed=72
	f.invulnerable=0
	return f

func still(f: Combat, kind: String, offset: Vector2) -> Actor:
	var z := f.spawn(kind,P+offset)
	z.pos=P+offset
	z.speed=0
	z.delay=20
	return z

func advance(f: Combat, frames: int) -> void:
	for j in frames:
		f.update(DT,Vector2.ZERO,false,false)

func damage(who: int, kind: String, frames: int, is_safe: bool) -> void:
	var f := arena(who)
	f.run.shields=0
	if frames>=0:
		f.dodge(Vector2.RIGHT)
		advance(f,frames)
	var z := still(f,"boss" if kind in ["rush","stomp","echo"] else ("orange" if kind=="orange" else "walker"),Vector2(45,0))
	z.pos=f.hero.pos
	z.takeoff=z.pos
	z.attack_kind=kind
	z.aim=f.hero.pos
	if kind=="rush":
		z.charge=0.52
		f._dash(z,DT)
	else:
		f._resolve(z)
	check((f.hero.hp==f.hero.maximum)==is_safe,"%d %s 第 %d 帧 保护=%s hp=%d"%[who,kind,frames,str(is_safe),f.hero.hp])

func dodge(who: int, town: Town) -> void:
	var f := arena(who)
	f.cast()
	f.hero.face=Vector2.UP
	check(f.dodge(Vector2.ZERO) and not f.is_aiming and f.cooldown==0,"打断预览 "+str(who))
	check(f.dodge_direction==Vector2.UP and not f.dodge(Vector2.DOWN),"无方向沿面朝方向、不可连按")
	advance(f,24)
	check(f.hero.pos.y<P.y-130 and f.dodge_left<0.0001 and f.spent==1,"0.4 秒动作结束，冷却未结束")
	advance(f,49)
	check(f.spent==0 and f.dodge(Vector2(1,1)) and f.dodge_direction.is_equal_approx(Vector2(1,1).normalized()),"1.2 秒充好、斜向闪避")
	f=arena(who)
	f.run.growth.ranks={"tailwind":1,"breath":1}
	check(is_equal_approx(f.dodge_cooldown(),0.9) and f.dodge_capacity()==2,"闪避强化")
	f.dodge(Vector2.RIGHT)
	advance(f,25)
	check(f.dodge(Vector2.LEFT) and f.spent==2 and not f.dodge(Vector2.RIGHT),"连续闪避上限")
	advance(f,85)
	check(f.spent==0,"两次充能都能恢复")
	f=arena(who)
	f.map.obstacle(Rect2(763,400,40,400))
	f.dodge(Vector2.RIGHT)
	advance(f,26)
	check(f.hero.pos.x<=746 and f.map.free_at(f.hero.pos),"闪避停在墙前")
	var origin := C.world(C.river_x(443)-C.river_half(443)-3,443)
	f=Combat.new(f.run,town,origin)
	f.dodge(Vector2.RIGHT)
	advance(f,26)
	check(town.free_at(f.hero.pos) and f.hero.pos.x<origin.x+88,"闪避不落水")
	for kind in ["swipe","orange","rush","stomp","echo","frog"]:
		for frame in [-1,0,8,14,15,20,26]:
			damage(who,kind,frame,frame>=0 and frame<15)

func block(who: int) -> void:
	var f := arena(who)
	var z := still(f,"orange",Vector2(310,0))
	f._telegraph(z,"orange",P,1.18)
	z.windup=0.12
	f._fire()
	advance(f,9)
	check(f.hero.hp==f.hero.maximum and z.windup==0 and "block" in f.sounds,"武器挡住下落的橘子 "+str(who))
	f=arena(who)
	z=still(f,"orange",Vector2(324,0))
	f._telegraph(z,"orange",P,1.18)
	z.windup=0.6
	f._intercept(P+Vector2(150,0),P+Vector2(170,0),DT)
	check(z.windup>0,"高处的橘子不会被隔空挡住")
	f.map.obstacle(Rect2(790,480,30,250))
	z.windup=0.1
	f._intercept(P,P+Vector2(26,0),DT)
	check(z.windup>0,"隔着掩体不能拦截")
	f=arena(who)
	f.map.obstacle(Rect2(790,480,30,250))
	z=still(f,"pot",Vector2(150,0))
	f.hero.face=Vector2.RIGHT
	f.cast()
	var points := f.magic.points.duplicate()
	var rays := f.magic.rays.duplicate()
	f.cast()
	check(f.magic.points==points and f.magic.rays==rays,"预览与释放几何相同 "+str(who))
	advance(f,120)
	check(z.hp==z.maximum,"大招不隔墙计伤 "+str(who))

func elements() -> void:
	var f := arena(1)
	var z := still(f,"pot",Vector2(135,0))
	f._fire()
	advance(f,19)
	check(z.chill>1 and z.freeze<=0 and z.hp==98,"雪花首击减速")
	f._fire()
	advance(f,19)
	check(z.freeze>0 and z.hp==64,"雪花连击冻结")
	advance(f,74)
	check(z.freeze==0 and z.chill==0,"正常解冻")
	f=arena(1)
	f.run.growth.ranks={"snow":1,"shard":1}
	z=still(f,"pot",Vector2(132,0))
	f._fire()
	advance(f,16)
	check(z.freeze>0,"初雪第一击冻结")
	f._fire()
	advance(f,16)
	check(z.hp==44,"碎冰第二击加伤")
	f=arena(2)
	z=still(f,"pot",Vector2(180,0))
	var side := still(f,"walker",Vector2(180,80))
	var far := still(f,"walker",Vector2(180,114))
	f._fire()
	advance(f,19)
	check(z.maximum-z.hp==24 and side.maximum-side.hp==15 and far.hp==far.maximum,"火球只对附近目标附加爆炸伤害")
	f.run.growth.ranks={"ember":1,"blast":2,"wildfire":1}
	f._fire()
	advance(f,22)
	check(side.burn>0 and z.burn>0 and far.burn>0,"火焰扩大波及并引燃")
	f=arena(0)
	z=still(f,"pot",Vector2(175,0))
	side=still(f,"pot",Vector2(175,192))
	f._fire()
	advance(f,13)
	check(z.mark>0 and z.hp==104 and side.hp==132,"飞来骨去程留印")
	advance(f,86)
	check(z.mark==0 and z.hp<90 and side.hp<92 and f.shots.is_empty(),"折返触发雷印和连锁")
	f=arena(3)
	z=still(f,"pot",Vector2(135,0))
	side=still(f,"pot",Vector2(260,0))
	f._fire()
	advance(f,38)
	check(z.pos.x>P.x+135 and side.pos.x>P.x+260 and z.hp==113 and side.hp==113,"弯刀穿透推开，每人只伤一次")
	f.run.growth.ranks={"twin":1,"fan":1,"return":1}
	f._fire()
	check(f.shots.size()==2,"双月齐飞")
	f.cast()
	f.cast()
	check(f.magic.rays.size()==5,"满月五道风刃")
	var first := f.magic.strikes.duplicate()
	advance(f,85)
	check(first.size()==5 and first.all(func(r):return r.back and r.pos.distance_to(P)<1),"首轮月牙按原路飞回")
	check(f.magic.next_event==2 and not f.magic.strikes.is_empty(),"第一轮回来后仍有第二轮")
	advance(f,135)
	check(f.magic.next_event==3 and f.magic.strikes.is_empty() and f.skill_time==0,"三轮月牙全部回收")
	f=arena(3)
	f.map.obstacle(Rect2(645,244,30,236))
	var covered := still(f,"pot",Vector2(-103,-311))
	var moving := still(f,"pot",Vector2(410,0))
	f.cast()
	f.cast()
	advance(f,6)
	moving.pos+=Vector2(0,169)
	advance(f,45)
	check(moving.hp==100 and covered.hp==132,"已发射的月牙跟着追兵转弯，隔墙不伤")
	moving.hp=0
	var fresh := still(f,"pot",Vector2(-330,188))
	advance(f,80)
	check(fresh.hp==100,"第二轮自动寻找新目标")

func trails(id: int) -> void:
	var f := arena(id)
	var z := still(f,"pot",Vector2(46,0))
	f.dodge(Vector2.RIGHT)
	advance(f,10)
	match id:
		0: check(z.hp==108 and not f.magic.ribbons.is_empty(),"雷光滑步")
		1: check(z.chill>0 and z.freeze==0,"翻滚留下霜")
		2: check(z.burn>0 and z.hp<132,"火星侧跃")
		3: check(z.pos.x>P.x+120 and z.hp<132,"侧翻掀风")
	f=arena(id)
	f.run.growth.ranks={"frost_step":1,"fire_step":1,"spark":1,"twister":1}
	z=still(f,"pot",Vector2(30,0))
	var side := still(f,"pot",Vector2(-48,0))
	f.dodge(Vector2.RIGHT)
	advance(f,37)
	match id:
		0: check(side.hp==108,"滑步连锁")
		1: check(z.freeze>0,"强化冰冻足迹")
		2: check(z.hp<100,"侧跃火星连爆")
		3: check(f.magic.hazards.size()==1 and f.magic.hazards[0].kind=="wind","强化龙卷")
	f=arena(id)
	z=still(f,"boss",Vector2(66,0))
	var original := z.pos
	f.dodge(Vector2.RIGHT)
	advance(f,30)
	f._fire()
	f.cast()
	f.cast()
	advance(f,113)
	check(z.pos==original and z.freeze==0,"大脚怪不被永久冻结或吹出场地")

func rare_skills() -> void:
	var f := arena(0)
	f.run.growth.ranks={"storm":1}
	var targets := []
	for j in 6:
		var target := still(f,"pot",Vector2(165,0).rotated(j*TAU/6))
		targets.append(target)
	f.cast()
	f.cast()
	advance(f,52)
	check(targets.all(func(z):return z.hp==34),"六个雷印各触发一次")
	advance(f,67)
	check(targets.all(func(z):return z.hp==0),"回响雷鸣的第二轮涵盖所有六个目标")
	f=arena(1)
	f.run.growth.ranks={"avalanche":1}
	var center := still(f,"pot",Vector2(210,0))
	var edge := still(f,"pot",Vector2(210,152))
	f.cast()
	f.cast()
	advance(f,52)
	check(center.hp==68 and edge.hp==132,"冰棱相邻两排不重复伤害，碎裂前侧边安全")
	check(is_equal_approx(f.magic.elapsed+f.skill_time,f.run.hero().duration),"冰晶迸发保持冰川的原时长")
	advance(f,67)
	check(center.hp==20 and edge.hp==84,"冰晶迸发会打到预览两侧")
	f=arena(2)
	f.run.growth.ranks={"bloom":1}
	for j in 5:
		still(f,"pot",Vector2(275,0).rotated(j*TAU/5))
	f.cast()
	f.cast()
	advance(f,120)
	check(f.enemies.size()==5 and f.enemies.all(func(z):return z.hp==50),"盛夏花火的五个独立爆点都能二次引爆")

func tower_skills(who: int) -> void:
	var f := arena(who)
	var g := f.run.growth
	var tag: String=f.run.hero().name
	for id in ["focus","swift","reach","echo","pierce","triple","companion"]:
		g.ranks[g.prefix+id]=1
	if who==3:
		g.ranks[g.prefix+"twin"]=1
	f._fire()
	check(f.shots.size()==(5 if who==3 else 4),tag+"三发、分身与双月叠加")
	check(f.shots[0].power==roundi(f.hero.power*1.3) and f.shots[-1].power==ceili(f.power()*0.65),tag+"普通武器与伙伴的攻击力")
	check(f.shots[-1].pos==f.companion_pos() and f.shots[0].pos==P,tag+"伙伴单独出手")
	check(f.shots[0].left==2+int(who in [0,3]) and f.reach()==Combat.REACH+120,tag+"穿透与射程")
	check(is_equal_approx(f.hero.delay,f.run.hero().gap/1.25) and f.run.cooldown()==f.run.hero().cd-1,tag+"加快攻击与缩短冷却")
	f=arena(who)
	g=f.run.growth
	var edge := still(f,"pot",Vector2(93,43))
	f.hero.face=Vector2.RIGHT
	f._fire()
	var shot: Dictionary=f.shots[0]
	shot.target=null
	shot.velocity=Vector2(770,0)
	f._projectile(shot,0.12)
	check(edge.hp==edge.maximum,tag+"武器原尺寸擦边而过")
	var orange := still(f,"orange",Vector2(176,0))
	f._telegraph(orange,"orange",P,1.18)
	orange.windup=0.4
	var point := Combat.orange_pos(orange)+Vector2(0,f.hero.height*0.45+(f.shot_size()+41)*0.4+3)
	f._intercept(point-Vector2(20,0),point,0)
	check(orange.windup>0,tag+"原尺寸在橘子外")
	g.ranks[g.prefix+"size"]=1
	f._intercept(point-Vector2(20,0),point,0)
	check(orange.windup==0,tag+"武器放大后拦截边缘橘子")
	f._fire()
	shot=f.shots[-1]
	shot.target=null
	shot.velocity=Vector2(770,0)
	f._projectile(shot,0.12)
	check(edge.hp<edge.maximum,tag+"武器放大后命中原来够不到的追兵")
	f=arena(who)
	g=f.run.growth
	g.ranks[g.prefix+"ward"]=1
	f._powers(14.9)
	check(f.run.shields==0,tag+"护盾等待十五秒")
	f._powers(0.11)
	f._powers(15)
	check(f.run.shields==1,tag+"自动护盾不能囤积")
	f.hurt(500)
	check(f.hero.hp==f.hero.maximum and f.run.shields==0,tag+"护盾实际挡伤")
	g.ranks[g.prefix+"orbit"]=1
	var close := still(f,"pot",f.orbit_pos(1)-P)
	f._powers(DT)
	check(close.hp<close.maximum,tag+"两把环绕武器能独立攻击")
	g.ranks.clear()
	g.ranks[g.prefix+"pulse"]=1
	var before := close.hp
	f._powers(4.9)
	check(close.hp==before,tag+"元素脉冲没有提前触发")
	f._powers(0.11)
	check(close.hp<before,tag+"五秒元素攻击")
	g.ranks.clear()
	g.ranks[g.prefix+"finish"]=1
	var other := still(f,"pot",close.pos-P+Vector2(34,0))
	f.hit(close,999)
	f._powers(DT)
	check(other.hp<other.maximum and f.bursts.is_empty(),tag+"击败触发元素爆发，不重复伤害")

func _initialize() -> void:
	var town := Town.new()
	for id in 4:
		dodge(id,town)
		block(id)
		trails(id)
		tower_skills(id)
	elements()
	rare_skills()
	print("Abilities: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

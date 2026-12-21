extends SceneTree

const Plan := preload("res://game/expedition/plan.gd")
const Kit := preload("res://game/expedition/loadout.gd")
const Battle := preload("res://game/expedition/battle.gd")
const Field := Battle.Field
const W := Battle.Weapons
var checks := 0
var failures := 0

func check(is_ok: bool, label: String) -> void:
	checks+=1
	if not is_ok:
		failures+=1
		printerr(label)

func targets(weapon: int, count: int, advanced: bool, mastery := 3, modification := "集中", seconds := 20) -> float:
	var kit := Kit.new(weapon/2,weapon%2==1)
	if advanced:
		kit.mastery=mastery
		kit.grant(Kit.SKILLS[kit.hero_id][0])
		kit.grant(Kit.RELICS[kit.hero_id])
		kit.grant(modification)
	return preload("res://tests/targets.gd").measure(kit,count,seconds)

func test_tower() -> void:
	for after in [0,3,4]:
		var failed: bool=after>0
		var b := Battle.new(Plan.new(0,2,3027,-1,"tower"),Kit.new())
		for i in 3000:
			b.update(1.0/60,Vector2.ZERO,false,false)
			if b.is_defending and failed and b.wave>=after:
				b.hero.pos=Field.CENTER
			if b.is_failed:
				check(b.enemies.size()==3 and b.is_box_open and not b.is_defended,"失败只罚一波，丢箱")
				b.enemies.clear()
				b.update(0.1,Vector2.ZERO,false,false)
				break
			b.enemies.clear()
			if b.is_cleared:
				break
		check(b.is_cleared and b.is_failed==failed and b.is_defended!=failed,"守塔结算")
		check(b.wave==(after+1 if failed else 4),"第几波失守，撤销后面拆塔波，只加一波追兵")
	var pressure := Battle.new(Plan.new(0,2,3027,-1,"tower"),Kit.new())
	pressure.wave=2
	pressure.spawn_wave(2)
	pressure.hero.pos=pressure.field.post+Vector2(0,65)
	for i in 1800:
		pressure.update(1.0/60,Vector2.ZERO,false,false)
		if pressure.is_failed:
			break
	check(pressure.tower_hp==0 and pressure.is_failed,"放任拆塔怪进攻会击毁哨塔")

func test_builds() -> void:
	var kit := Kit.new(0,true)
	kit.grant("跳火")
	kit.grant("旧铜线")
	var b := Battle.new(Plan.new(0,1,100),kit)
	var z := b.spawn("walker",b.hero.pos+Vector2(120,0))
	W._contact(b,z,1,true)
	check(z.mark>0,"第一箭挂印")
	W._contact(b,z,2,true)
	check(z.mark>0 and b.wire>0 and z.hp<z.maximum-50,"第二箭引爆并回印")
	W._contact(b,z,3,true)
	check(z.mark>0,"第三箭刷新印记")
	kit.grant("守望灯")
	kit.hp=25
	b.hurt(5,z.pos)
	check(kit.shield==0 and kit.lights_used==0,"低血进房不能触发")
	b.invulnerable=0
	kit.hp=31
	b.hurt(5,z.pos)
	check(kit.shield==12 and kit.lights_used==1,"受击跌破阈值触发")
	b.invulnerable=0
	kit.hp=31
	b.hurt(20,z.pos)
	check(kit.shield==0 and kit.lights_used==1,"同房不再触发")
	kit.grant("旧车票")
	b.invulnerable=0
	b.hurt(200,z.pos)
	check(kit.hp==20 and not kit.owns("旧车票"),"车票挡一次致命伤")
	kit.pocket="糯米饭"
	b.eat(15)
	check(kit.hp==35 and kit.pocket=="糯米饭","吃苹果不占口袋")
	b.use_item()
	b.enemies.clear()
	b.update(0.05,Vector2.ZERO,false,false)
	check(kit.pocket=="糯米饭" and b.meal==0,"清场打断吃饭")
	for id in [1,3]:
		kit=Kit.new(id,true)
		kit.grant(Kit.SKILLS[id][0])
		kit.grant(Kit.RELICS[id])
		b=Battle.new(Plan.new(4,8,31),kit)
		z=b.spawn("boss",Field.CENTER+Vector2(120,0))
		b.cooldown=5
		for i in 3:
			z.crack_wait=0
			if id==1:
				W._frost(b,z,3)
			else:
				W._push(b,z,30)
		check(z.break_time==3 and z.hp<z.maximum and z.freeze==0,"首领不硬控但触发伤害")
		check(kit.shield==4 if id==1 else b.cooldown==3,"冰哨和风车叶")
		if id==1:
			for i in 5:
				b.whistle=0
				W.shatter(b,z)
			check(kit.shield==8,"碎冰哨每房最多八点")

func test_timing() -> void:
	var b := Battle.new(Plan.new(1,5,100),Kit.new(3))
	var boss := b.spawn("boss",b.field.start_at+Vector2(200,0))
	for i in 3:
		W._push(b,boss,36)
	check(boss.cracks==1,"同一秒内的连续风推只算一格")
	for i in 4:
		boss.update_timers(1.01)
		W._push(b,boss,36)
	check(boss.cracks==2 and boss.crack_lock>0 and boss.break_time>0,"易伤时只能预存两格")
	boss.update_timers(1.01)
	W._push(b,boss,36)
	check(boss.cracks==2 and boss.break_time<=0,"易伤结束仍需等满间隔")
	boss.update_timers(3.01)
	check(boss.cracks==2 and boss.break_time<=0,"冷却结束不会自动破防")
	W._push(b,boss,36)
	check(boss.cracks==0 and boss.break_time==3,"间隔六秒后再命中破防")
	boss.attack_kind="beat"
	boss.windup=0.7
	boss.aim=b.machine
	boss.radius=171
	b.use_machine()
	check(boss.windup>0 and b.charge_cd==0,"第一拍误按不消耗机关")
	boss.attack_count=2
	b.use_machine()
	check(boss.windup==0 and boss.stagger>0 and boss.expose>0 and boss.attack_count==3,"金钟打断第三拍")
	b=Battle.new(Plan.new(0,1,111),Kit.new())
	var z := b.spawn("runner",b.hero.pos+Vector2(128,0))
	z.attack_kind="dash"
	z.aim=b.hero.pos
	z.windup=0.25
	z.radius=37
	var start := z.pos
	W._push(b,z,36)
	check(z.pos==start and z.in_danger(b.hero.pos) and not z.in_danger(b.hero.pos+Vector2(0,29)),"锁定后保持贴地的短扑判定")
	b.wave=4
	b.evade(Vector2.UP)
	b.strike(z,10000)
	b.update(1.0/60,Vector2.ZERO,false,false)
	check(b.is_cleared and b.dodge==0 and b.total_damage==250,"闪避途中清场能立即互动，溢出伤害不算进账本")
	var duration := b.combat_seconds
	b.update(0.25,Vector2.ONE,false,false)
	check(b.combat_seconds==duration,"清场走向红箱不增加交战用时")

func test_food_and_fire() -> void:
	var kit := Kit.new(2,true)
	kit.grant("余烬")
	kit.grant("陶火盆")
	var b := Battle.new(Plan.new(4,8,404),kit)
	var z := b.spawn("boss",b.hero.pos+Vector2(113,0))
	for frame in 180:
		if frame%30==0:
			W._ignite(b,z)
		z.update_timers(1.0/60)
		W.burn(b,z,1.0/60)
	check(z.maximum-z.hp==roundi(W.POWER[5]*(0.2*6+0.9)),"刷新火种不推迟余烬和陶火盆跳伤")
	var before := z.hp
	for frame in 210:
		W.update(b,1.0/60,true)
		if frame==125:
			before=z.hp
	check(b.heat>2 and z.hp<before-70,"温火没有一秒停喷")
	kit.pocket="糯米饭"
	kit.hp=70
	z.delay=5
	b.use_item()
	b.update(0.1,Vector2.RIGHT,false,false)
	check(b.meal==0 and kit.pocket=="糯米饭" and kit.hp==70,"走动打断进食")
	b.use_item()
	b.hurt(8,z.pos)
	check(b.meal==0 and kit.pocket=="糯米饭","受击打断进食")
	var previous := kit.hp
	b.use_item()
	for i in 91:
		b.update(1.0/60,Vector2.ZERO,false,false)
	check(kit.hp==previous+25 and kit.pocket=="","战斗中站稳一秒半才吃掉糯米饭")

func test_control() -> void:
	var b := Battle.new(Plan.new(0,1,101),Kit.new(2,true))
	var far := b.spawn("walker",b.hero.pos+Vector2(268,0))
	W.update(b,0.1,true)
	check(b.spray==0 and far.pos==far.origin,"远端起喷保留推退机会")
	var near := b.spawn("walker",b.hero.pos+Vector2(97,0))
	W.update(b,0.1,true)
	check(near.pos.x>near.origin.x+55 and b.spray==3,"贴身喷射推开追兵")
	var pos := near.pos
	W.update(b,0.1,true)
	check(near.pos==pos,"推退间隔内不会连续击退")
	b=Battle.new(Plan.new(0,1,101),Kit.new(3,true))
	near=b.spawn("walker",b.hero.pos+Vector2(138,26))
	var focus := b.hero.pos+Vector2(142,0)
	W._push(b,near,26,true,focus)
	check(near.pos.distance_to(focus)<2 and near.bounce_wait==1,"双风挤向交点并触发撞墙")
	for distance in [0,12,62,200]:
		b=Battle.new(Plan.new(0,1,101),Kit.new(3,true))
		b.hero.pos=Vector2(132,250)
		near=b.spawn("walker",b.hero.pos+Vector2.DOWN*Field.PLANE*distance)
		check(b.field.free_at(near.pos) and b.field.can_see(b.hero.pos,near.pos),"贴墙能看见目标")
		W._launch(b,near)
		for gust in b.shots:
			check(b.field.can_see(b.hero.pos,gust.p),"纸鸢扇不能从墙后出手")
		for frame in 15:
			W._projectiles(b,1.0/60)
		check(near.hits==2 and near.bounce_wait>0,"贴身或靠墙时双风仍能合拢 "+str(distance))
	b=Battle.new(Plan.new(0,1,101),Kit.new())
	near=b.spawn("walker",b.hero.pos+Vector2(144,44))
	var origin := b.hero.pos+Vector2(260,0)
	var home := (b.hero.pos-origin)/Field.PLANE
	var shot := {"p":origin,"hit":[]}
	check(W._return_path(b,shot,home)==home,"没有雷印时飞来骨直线回手")
	near.mark=4
	check(W._return_path(b,shot,home).y>0,"飞来骨回程能追到侧面的雷印")
	shot.hit.append(near.serial)
	check(W._return_path(b,shot,home)==home,"回程不重复引爆同一人")

func _initialize() -> void:
	test_builds()
	test_tower()
	test_timing()
	test_food_and_fire()
	test_control()
	for weapon in 8:
		var results := []
		for advanced in [false,true]:
			for count in [1,5]:
				var measured := targets(weapon,count,advanced)
				results.append(measured)
				var goal := (150 if count==1 else 370) if advanced else (100 if count==1 else 200)
				check(absf(measured/goal-1.0)<0.08,"二十秒靶场偏差 "+Kit.WEAPONS[weapon])
		for count in [1,5]:
			var last := targets(weapon,count,true,5,"扩散")
			var aimed := 170 if count==1 else 430
			results.append(last)
			check(absf(last/aimed-1.0)<0.08,"末段扩散构筑偏差 "+Kit.WEAPONS[weapon])
		print(Kit.WEAPONS[weapon],"  ",results)
	print("Encounters: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)


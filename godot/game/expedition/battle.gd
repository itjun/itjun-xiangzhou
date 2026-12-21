extends RefCounted

const Actor := preload("res://game/actor.gd")
const C := preload("res://game/catalog.gd")
const Plan := preload("res://game/expedition/plan.gd")
const Field := preload("res://game/expedition/field.gd")
const Kit := preload("res://game/expedition/loadout.gd")
const Foe := preload("res://game/expedition/foe.gd")
const Weapons := preload("res://game/expedition/weapons.gd")
const Enemy := preload("res://game/expedition/enemy.gd")
const DODGE_TIME := 0.4
const SAFE_TIME := 0.25
var plan: Plan
var kit: Kit
var field: Field
var hero: Actor
var enemies: Array = []
var sounds: Array = []
var voice := ""
var effects: Array = []
var shots: Array = []
var trails: Array = []
var time := 0.0
var wave := 0
var next_wave := 1.2
var serial := 0
var kills := 0
var total_damage := 0
var combat_seconds := 0.0
var supply := ""
var combo := 0
var cooldown := 0.0
var dodge := 0.0
var dash := Vector2.ZERO
var dodge_cd := 0.0
var invulnerable := 0.0
var fire_cd := 0.0
var heat := 0.0
var cooling := 0.0
var is_aiming := false
var is_cleared := false
var is_box_open := false
var is_first_hit := true
var is_first_spell := true
var is_lamp_used := false
var is_meal_used := false
var is_warded := false
var pad_wait := 0.0
var knee := 0.0
var wood := 0
var meal := 0.0
var signal_time := 0.0
var lure := Vector2.ZERO
var slowed := 0.0
var mint := 0.0
var spirit := 0.0
var spirit_id := -1
var is_first_dodge := true
var spirit_cd := 0.0
var wind := 0.0
var wind_wait := 0.0
var whistle := 0.0
var whistle_shield := 0
var snow_shields := 0
var wire := 0.0
var leaf := 0.0
var pot := 0.0
var spray := 0.0
var tower_hp := 100
var hold := 0.0
var away := 0.0
var is_defending := false
var is_failed := false
var is_defended := false
var charge_cd := 0.0
var machine := Vector2.ZERO
var cart := Vector2.ZERO
var gathered := 0
var escort := Vector2.ZERO
const SHELTER := 151.0
var is_switched := false
var hints := {}
var summary := ""
var hint_left := 0.0
var pending_skill: Array = []

func _init(level: Plan, build: Kit, modifiers := {}, is_resume := false) -> void:
	plan=level
	kit=build
	hints=modifiers.duplicate(true)
	field=Field.new(plan,hints.get("lane",0),hints.get("guarantee",false),hints)
	machine=field.lever
	cart=field.cart
	if plan.town:
		next_wave=2.25 if plan.is_boss else 1.55
		# 来塔边就是保护装车或修理的开始，省去站圈前的两波清场。
		if plan.is_tower:
			wave=2
	var info: Dictionary=C.HEROES[kit.hero_id]
	hero=Actor.new(info.id,field.start_at,kit.maximum(),kit.speed(),0,C.HERO_HEIGHT[kit.hero_id]*1.42)
	hero.hp=kit.hp
	hero.face=Vector2.RIGHT
	if is_resume:
		return
	if plan.activity=="":
		kit.shield=0
	if kit.owns("布腰带"):
		kit.protect(6)
	kit.protect(hints.get("shield",0))
	for buff in kit.temporary:
		if buff in Kit.SPIRITS:
			spirit_id=Kit.SPIRITS.find(buff)
			spirit=10
		elif buff=="竹篾衣":
			kit.protect(8)
		else:
			hints[buff]=true
	kit.temporary.clear()
	if plan.town and hints.has("hay") and not hints.has("lure") and plan.mechanism()!="草捆":
		hints.lure=hints.hay
	if hints.has("lure"):
		lure=Vector2(400,246 if hints.lure==0 else 594)
		if plan.town:
			lure=field._spot(lure+field.center-Field.CENTER,[field.lever,field.chest,field.post])
	if plan.is_boss and hints.get("stamp",false):
		kit.protect(10)
	if hints.get("ward",false) and (plan.is_escort() or plan.town):
		wood=18

func in_shelter() -> bool:
	return escort!=Vector2.ZERO and Field.area_distance(hero.pos,escort)<=SHELTER and field.can_see(hero.pos,escort)

func objective_done() -> bool:
	if not plan.town or field.goal==Vector2.ZERO:
		return false
	if plan.story==Plan.Stories.APPLES:
		return gathered==7
	if plan.story==Plan.Stories.CLOCK:
		return gathered==1
	return plan.mechanism()=="电箱" and field.goal==machine and is_switched

func _collect_nearby() -> void:
	if not plan.town or field.goal==Vector2.ZERO or objective_done():
		return
	if not field.apples.is_empty():
		for i in field.apples.size():
			var p := field.apples[i]
			if (gathered & (1<<i))!=0 or Field.area_distance(hero.pos,p)>86 or not field.can_see(hero.pos,p):
				continue
			gathered|=1<<i
			kit.protect(2)
			fx("apple",p,field.goal,0.55)
			sounds.append("flower")
			message("苹果装好了，打完就能走！" if gathered==7 else "捡到苹果，护盾加 2",1.4)
	elif plan.story==Plan.Stories.CLOCK and plan.stage<4 and Field.area_distance(hero.pos,field.goal)<100 and field.can_see(hero.pos,field.goal):
		gathered=1
		if cooldown>0:
			cooldown=maxf(0,cooldown-2.0)
		else:
			hints.quick=true
		fx("switch",field.goal,hero.pos,0.52)
		sounds.append("flower")
		message(["齿轮","钟摆","发条"][plan.stage-1]+"收好了！大招冷却少两秒。")

func can_finish() -> bool:
	if objective_done():
		return true
	if is_cleared and plan.town and ((hero.pos-plan.center)/Field.RADIUS).length()>=1:
		return true
	return field.goal==Vector2.ZERO or (Field.area_distance(hero.pos,field.goal)<=126 and field.can_see(hero.pos,field.goal))

func message(line: String, duration := 2.0) -> void:
	summary=line
	hint_left=duration

func fx(kind: String, start: Vector2, end: Vector2, duration := 0.25, amount := 0.0) -> void:
	effects.append({"kind":kind,"a":start,"b":end,"duration":duration,"left":duration,"value":amount})

func nearest(at: Vector2, reach: float, except := [], sight := true) -> Foe:
	var found: Foe
	var best := reach
	for z: Foe in enemies:
		if z.hp<=0 or z in except:
			continue
		var d := Field.area_distance(at,z.pos)
		if d<=best and (not sight or field.can_see(at,z.pos)):
			best=d
			found=z
	return found

func strike(z: Foe, amount: float, is_summon := false) -> void:
	if z.hp<=0 or amount<=0:
		return
	if z.is_fake:
		z.hp=0
		return
	if z.is_leader and plan.story==3 and z.reveal<2:
		z.reveal+=1
		if z.reveal==2:
			for shadow: Foe in enemies:
				if shadow.is_fake:
					shadow.hp=0
			message("找到真身了！")
	if z.is_guarded and z.expose<=0 and z.freeze<=0 and z.stagger<=0 and z.face.dot((hero.pos-z.pos).normalized())>0.2:
		amount*=0.85 if z.is_leader else 0.67
	if kit.enhanced and z.is_leader:
		amount*=1.18
	if z.break_time>0:
		amount*=1.25
	if z.expose>0:
		amount*=1.18
	# 竹筒焰每秒结算十次。保留零头，避免小额伤害逐次四舍五入吞掉升级收益。
	var exact := amount+z.damage_fraction
	var loss := roundi(exact)
	z.damage_fraction=exact-loss
	total_damage+=mini(z.hp,loss)
	z.hp=maxi(0,z.hp-loss)
	z.hurt=0.1
	if z.is_elite and z.attack_kind=="call" and z.windup>0:
		z.windup=0
		z.delay=2.0
		message("哨声被打断了")
	if z.hp==0:
		kills+=1
		fx("fall",z.pos,z.pos,0.34)
		if z.is_leader:
			sounds.append("boss-defeat")
		elif sounds.size()<2:
			sounds.append(C.HEROES[kit.hero_id].sound+"-defeat-0")
		if not is_summon and z.burn>0 and kit.owns("陶火盆") and pot<=0:
			pot=2
			var hit := [z]
			for i in 2:
				var other := nearest(z.pos,270,hit)
				if not other:
					break
				hit.append(other)
				other.burn=3
				fx("fire",z.pos,other.pos)
				strike(other,Weapons.base(self)*0.8)
	elif effects.size()<25:
		fx("hit",z.pos,z.pos,0.24,loss)

func hurt(amount: int, source: Vector2, push := 0.0, slow := false) -> void:
	if invulnerable>0 or kit.hp<=0 or is_cleared:
		return
	meal=0
	if is_first_hit:
		amount-=[0,4,7][kit.rank("藤甲")]
		is_first_hit=false
	if knee>0 and pad_wait<=0 and kit.rank("护膝")>0:
		amount=roundi(amount*[1.0,0.8,0.7][kit.rank("护膝")])
		knee=0
		pad_wait=8
	if kit.weapon==3 and hero.attack>0.15 or kit.weapon==5 and hero.attack>0:
		amount=roundi(amount*0.85)
	if in_shelter():
		amount=maxi(0,amount-2)
	if wood>0:
		amount=maxi(0,amount-wood)
		wood=0
	var blocked := mini(kit.shield,maxi(0,amount))
	kit.shield-=blocked
	var before := kit.hp
	kit.hp=maxi(0,kit.hp-maxi(0,amount-blocked))
	var stable: float=[1.0,0.75,0.6][kit.rank("稳步")]
	if slow and mint<=0:
		slowed=2.2*stable
	if push>0:
		var landing := field.slide(hero.pos,(hero.pos-source).normalized()*push*stable)
		# 亲子守塔时，绳圈拦下会把人推出去的那一下。主动走出圈和闪避不受影响。
		var is_protected := plan.is_family and plan.is_tower and not is_failed and not is_defended and field.in_ring(hero.pos)
		if not is_protected or field.in_ring(landing):
			hero.step(landing)
	invulnerable=1.2 if plan.is_family else 0.75
	if kit.hp==0 and kit.owns("旧车票"):
		kit.hp=20
		kit.spent.append("旧车票")
		kit.relics.erase("旧车票")
		invulnerable=1.5
		message("旧车票护住了你")
	elif kit.hp>0 and kit.owns("守望灯") and not is_lamp_used and kit.lights_used<2 and before*10>=kit.maximum()*3 and kit.hp*10<kit.maximum()*3:
		is_lamp_used=true
		kit.lights_used+=1
		kit.protect(12)
		for z: Foe in enemies:
			if not z.is_leader and Field.area_distance(hero.pos,z.pos)<230:
				z.step(field.slide(z.pos,(z.pos-hero.pos).normalized()*150))
		message("守望灯亮了，护盾 +12")
	hero.hp=kit.hp
	hero.hurt=0.22 if kit.hp<before else 0.0
	sounds.append("player-hurt" if hero.hurt>0 else "block")
	if before>kit.maximum()*0.3 and kit.hp<=kit.maximum()*0.3:
		voice="critical"

func eat(amount: int) -> void:
	if kit.hp==kit.maximum() and amount==15:
		kit.protect(5)
	else:
		if not is_meal_used and kit.hp<kit.maximum():
			amount+=[0,4,7][kit.rank("药囊")]
			is_meal_used=true
		kit.heal(amount)
		hero.hp=kit.hp
	sounds.append("flower")

func use_item() -> void:
	if kit.pocket=="" or meal>0 or kit.hp<=0:
		return
	match kit.pocket:
		"糯米饭":
			if not has_targets() or kit.hp==kit.maximum() or dodge>0:
				message("战斗中受伤时，站稳再吃")
				return
			meal=1.5
			return
		"竹护板":
			if wood>0:
				message("已经举起护板了")
				return
			wood=18
		"薄荷水":
			slowed=0
			mint=4
		"响铃":
			hints.erase("lure")
			lure=hero.pos
			signal_time=4
			var closest: Foe
			for z: Foe in enemies:
				if z.attack_kind=="throw" and z.windup>0 and (not closest or z.aim.distance_to(hero.pos)<closest.aim.distance_to(hero.pos)):
					closest=z
			if closest:
				closest.windup=0
				closest.delay=1.8
		"修理包":
			if plan.is_tower and not is_failed:
				if tower_hp==100:
					message("塔没有受损")
					return
				tower_hp=mini(100,tower_hp+30)
			else:
				kit.protect(10)
	message("用掉了"+kit.pocket)
	kit.use_first()
	sounds.append("flower")

func evade(move: Vector2) -> void:
	if dodge_cd>0 or is_cleared:
		return
	dash=move.normalized() if move.length_squared()>0.02 else hero.face
	if dash.is_zero_approx():
		dash=Vector2.DOWN
	dodge=DODGE_TIME
	dodge_cd=1.2
	invulnerable=maxf(invulnerable,SAFE_TIME+(0.15 if is_first_dodge and kit.owns("青布巾") else 0.0))
	is_first_dodge=false
	is_aiming=false
	meal=0
	sounds.append("dodge")
	if kit.rank("风幕") and wind_wait<=0:
		wind=1.0
		wind_wait=4.0

func has_targets() -> bool:
	return enemies.any(func(z):return z.hp>0 and not z.is_fake)

func spawn(kind: String, at: Vector2) -> Foe:
	var z: Foe
	if kind=="boss":
		var skin: String=["pot","drum","door","frog","boss"][plan.story]
		z=Foe.new(skin,at,plan.leader_health(),109 if plan.is_family else 117,roundi(plan.damage*1.5),163 if plan.story!=4 else 194)
		z.is_leader=true
		z.is_guarded=plan.story==2
	elif kind=="frog":
		z=Foe.new("frog",at,1,117,plan.damage,163)
		z.is_fake=true
	elif kind=="elite":
		var endurance := (13 if plan.is_family else 18) if plan.town else 36
		z=Foe.new(["pot","door","drum"][plan.elite],at,plan.single*endurance,118,roundi(plan.damage*1.4),128)
		z.is_elite=true
		z.is_guarded=plan.elite!=2
	else:
		var stats: Dictionary=Plan.MONSTERS[kind]
		z=Foe.new(kind,at,roundi(stats.hp*plan.hp_scale),stats.speed,plan.damage,stats.height)
	serial+=1
	z.serial=serial
	z.delay=0.46+float(serial%4)*0.13
	z.face=(hero.pos-at).normalized()
	enemies.append(z)
	return z

func spawn_wave(index: int) -> void:
	var kinds := plan.wave(index)
	var points := field.arrivals(plan,index,hero.pos,kinds.size())
	for i in kinds.size():
		var z := spawn(kinds[i],points[i])
		if plan.zone==5 and not plan.is_boss and not plan.is_elite and index==0 and z.kind=="walker" and not enemies.any(func(m):return m.is_drummer):
			z.is_drummer=true
			z.kind="drum"
		# 增援先在侧巷露面，再加入追击。用已有的停步计时，能受击且可续玩。
		if plan.formation=="support" and i>=mini(4,kinds.size()-1):
			z.stagger=1.5
		z.is_breaker=plan.is_tower and index in [2,3] and i<2
		if plan.town and hints.get("barricade",false) and index==(2 if plan.is_tower else 0) and not z.is_leader and not z.is_elite:
			z.stagger=2.0
			fx("switch",z.pos,z.pos,0.48)
			message("木盾拦住了第一波追兵！")
		if plan.is_boss and plan.story==3:
			Enemy.split(self,z)
	wave+=1
	if wave==1 and hints.has("lure"):
		signal_time=4
	if plan.is_tower and index==2:
		if plan.town:
			hint_left=0
		is_defending=true
		voice="started"

func _waves(dt: float) -> void:
	if plan.is_boss and wave>0 and not enemies.any(func(z):return z.is_leader):
		enemies.clear()
	if plan.is_tower and is_defending:
		if field.in_ring(hero.pos):
			hold+=dt
			away=0
		else:
			away+=dt
		if tower_hp<=0 or away>=5:
			is_failed=true
			is_defending=false
			is_box_open=true
			spawn_wave(4)
			message("失守了！清掉追兵还能继续走",3)
			voice="abandoned"
		elif hold>=plan.hold_time():
			is_defending=false
			is_defended=true
			message("守住了！赶走剩下的追兵")
		elif wave==3 and hold>=floorf(plan.hold_time()/2):
			spawn_wave(3)
		return
	if plan.is_elite and wave==1:
		var captain := enemies.filter(func(z):return z.is_elite)
		if captain.is_empty() or captain[0].hp*2<=captain[0].maximum:
			spawn_wave(1)
		return
	if not enemies.is_empty():
		next_wave=1.25 if plan.town else 2.0
		return
	if escort!=Vector2.ZERO and wave>0 and wave<=field.escort_stops.size():
		# 只在清场间隙走。接应范围随祖孙移动，不跟上也不会惩罚或卡关。
		var dest := field.escort_stops[wave-1]
		if field.escort_path.is_empty() or field.escort_path[-1]!=dest:
			field.escort_path=field.path(escort,dest)
		var step := field.steer(escort,field.escort_path)
		escort=field.slide(escort,step.limit_length(dt*198))
	meal=0
	var done := plan.is_definite_end(wave) or is_defended or is_failed
	if cart!=Vector2.ZERO and wave>0:
		var total := 4 if plan.is_tower else (2 if plan.is_elite else plan.wave_count)
		var target_x := lerpf(field.route_points[0].x,field.route_points[-1].x,1.0 if done else float(wave)/total)
		cart.x=move_toward(cart.x,target_x,dt*225)
		if done and cart.x<target_x:
			return
	if done:
		is_cleared=true
		is_aiming=false
		dodge=0
		shots.clear()
		sounds.append("checkpoint")
		voice="key_drop" if plan.story==4 and plan.stage==1 else ""
		return
	next_wave-=dt
	if next_wave<=0:
		if plan.is_tower and wave==2 and not field.in_ring(hero.pos):
			message("回光圈，开始守塔",0.3)
			next_wave=0
			return
		spawn_wave(wave)

func ring_bell(z: Foe) -> void:
	z.stagger=2.2
	z.expose=3.5
	z.delay=2.1
	fx("switch",machine,machine,0.5)
	sounds.append("tower-chime")
	message("金钟打断了第三拍！")

# 预告、按钮和按键都看同一圈。没来得及按，落锤时也会由鼓声敲响钟。
func bell_target() -> Foe:
	if not plan.is_boss or plan.story!=1 or charge_cd>0 or is_cleared:
		return null
	for z: Foe in enemies:
		if z.is_leader and z.hp>0 and z.attack_kind=="beat" and z.attack_count%3==2 and z.windup>0 and Field.area_distance(machine,z.aim)<=z.radius+48:
			return z
	return null

func machine_ready() -> bool:
	if machine==Vector2.ZERO or is_cleared or charge_cd>0:
		return false
	return not (plan.is_boss and plan.story==1) or bell_target()!=null

func use_machine() -> void:
	if machine==Vector2.ZERO or charge_cd>0:
		return
	var kind := plan.mechanism()
	if kind=="金钟" and plan.is_boss:
		var drummer := bell_target()
		if drummer==null:
			message("站在钟旁，等第三拍的红圈。",0.65)
			return
		drummer.windup=0
		drummer.attack_count+=1
		ring_bell(drummer)
		return
	charge_cd=12 if kind=="水闸" else 6
	if kind=="水闸" and field.gate.has_area():
		field.set_gate("water",field.gate,false)
	if kind=="空筐":
		machine=field.drop_basket(hero.face.x)
		fx("crate",field.lever,machine,0.36)
		message("空筐放好了，引它撞过去")
		return
	for z: Foe in enemies:
		var d := Field.area_distance(machine,z.pos)
		if (kind=="金钟" and d<355) or kind=="水闸" or (kind=="草捆" and absf(machine.x-z.pos.x)<160):
			z.expose=3
			if kind=="水闸" and z.charge<=0:
				z.step(field.slide(z.pos,Vector2(110 if machine.x<field.center.x else -110,0)))
			z.face=(z.pos-hero.pos).normalized()
			z.stagger=1.2
			z.windup=0
			if not z.is_elite:
				strike(z,240)
		elif kind in ["电箱","彩灯","桥栏","护灯铃"]:
			z.stagger=0.85
			z.expose=1.6
	if kind!="护灯铃":
		is_switched=true
	if kind=="草捆":
		fx("hay",machine,Vector2(machine.x,643),0.48)
	elif kind=="水闸":
		fx("water",machine,field.center+Vector2(546 if machine.x<field.center.x else -546,212),0.57)
	else:
		fx("switch",machine,machine,0.52)
	sounds.append("tower-chime")
	message({"水闸":"水闸打开，快绕到背后！","草捆":"草捆滚过去了","金钟":"钟声震开了追兵","电箱":"电源接通了","桥栏":"桥栏拦住了队长","彩灯":"彩灯晃住了影子","护灯铃":"叮铃铃！泥怪停住了，快保护灯串！"}[kind])

func update(dt: float, move: Vector2, fire: bool, sprint: bool) -> void:
	if kit.hp<=0:
		return
	time+=dt
	if spirit>0 and wave>0:
		spirit=maxf(0.0,spirit-dt)
		spirit_cd=maxf(0.0,spirit_cd-dt)
	for key in ["cooldown","dodge_cd","invulnerable","pad_wait","knee","signal_time","slowed","mint","wind","wind_wait","whistle","wire","leaf","pot","spray","charge_cd","hint_left"]:
		if get(key)>0:
			set(key,maxf(0.0,get(key)-dt))
	for event in effects:
		event.left-=dt
	effects=effects.filter(func(e):return e.left>0)
	hero.tick(dt)
	if not move.is_zero_approx():
		meal=0
	var speed := float(kit.speed())*(1.38 if sprint and (plan.town or not fire) else 1.0)
	if hints.has("赶路") and time<5:
		speed*=1.1
	if slowed>0:
		speed*=0.66
	if dodge>0:
		move=dash
		speed=650.0*(0.5+1.1*dodge/DODGE_TIME)
		dodge=maxf(0,dodge-dt)
		if dodge==0:
			knee=0.6
			Weapons.land(self)
	elif meal>0:
		meal=maxf(0,meal-dt)
		if not has_targets():
			meal=0
		elif meal==0:
			kit.use_first()
			eat(25)
	if move.length_squared()>0:
		var distance := move*Field.PLANE*speed*dt
		if is_cleared and plan.town:
			hero.step(plan.town.slide(hero.pos,distance))
		else:
			var next := field.slide(hero.pos,distance)
			if not plan.town or not plan.is_boss or Field.area_distance(next,plan.center)<1050 or Field.area_distance(next,plan.center)<Field.area_distance(hero.pos,plan.center):
				hero.step(next)
	if is_cleared:
		return
	combat_seconds+=dt
	_collect_nearby()
	Weapons.update(self,dt,fire and meal<=0 and dodge<=0)
	for z: Foe in enemies.duplicate():
		if z.hp>0 and kit.hp>0:
			Enemy.update(self,z,dt)
	enemies=enemies.filter(func(z):return z.hp>0)
	if kit.hp>0:
		_waves(dt)


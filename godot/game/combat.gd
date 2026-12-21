extends RefCounted

const C := preload("res://game/catalog.gd")
const Actor := preload("res://game/actor.gd")
const Terrain := preload("res://game/terrain.gd")
const Journey := preload("res://game/journey.gd")
const Element := preload("res://game/element.gd")
const Defense := preload("res://game/defense.gd")
const DODGE_TIME := 0.40
const PROTECTION := 0.25
const DODGE_SPAN := 184.0
const STRIDE := Vector2(1,0.76)
const REACH := 488.0
const ARMOR := 38
var guard := Defense.new()
var ward_time := 15.0
var pulse_time := 5.0
var orbit_time := 0.0
var sip_hits := 0
var bursts: Array[Vector2] = []
var map: Terrain
var run: Journey
var hero: Actor
var enemies: Array[Actor] = []
var fallen: Array[Actor] = []
var shots := []
var effects := []
var sounds := []
var reinforcements: Array[Vector2] = []
var rng := RandomNumberGenerator.new()
var time := 0.0
var invulnerable := 0.0
var cooldown := 0.0
var is_aiming := false
var skill_time := 0.0
var magic := Element.new()
var dodge_left := 0.0
var dodge_direction := Vector2.DOWN
var dodge_start := Vector2.ZERO
var dodge_end := Vector2.ZERO
var recharge := 0.0
var spent := 0
var dodge_count := 0
var last_hurt := -10.0
var is_called := false
var lure := Vector2.ZERO
var lure_left := 0.0
var last_sound := {}

func _init(journey: Journey, terrain: Terrain, spawn: Vector2) -> void:
	run = journey
	run.growth.prefix=run.hero().id+"_"
	map = terrain
	var h := run.hero()
	hero = Actor.new(h.id,spawn,run.max_hp(),run.speed(),h.power,C.HERO_HEIGHT[run.hero_id])
	invulnerable = 2.5

func sound(key: String) -> void:
	if time-last_sound.get(key,-5.0) > 0.065:
		last_sound[key] = time
		sounds.append(key)

func effect(kind: String, pos: Vector2, color: Color, size: float, duration: float, label := "") -> void:
	effects.append({"kind":kind,"pos":pos,"color":color,"size":size,"duration":duration,"life":duration,"label":label,"seed":rng.randf()*TAU})

func spawn(kind: String, here: Vector2, stage := -1, is_elite := false) -> Actor:
	var data: Array = C.ENEMIES[kind]
	var p := map.safe(here)
	if not p.is_finite():
		p = map.safe(hero.pos+Vector2(186,0))
	var hp: int = data[1]
	if stage in [4,5,7,9]:
		hp = roundi(hp*(1.15 if kind=="door" else 1.36))
	if is_elite:
		hp = roundi(hp*2.0)
	var size := 78.0
	match kind:
		"boss": size=181
		"frog": size=66
		"pot": size=87
		"runner": size=73
	if is_elite:
		size*=1.13
	var z := Actor.new(kind,p,run.growth.enemy_hp(hp),data[2],data[3]+run.growth.learned()/9,size)
	z.stage=stage
	z.delay=rng.randf_range(0.9,1.5)
	z.is_elite=is_elite
	z.face=p.direction_to(hero.pos)
	enemies.append(z)
	return z

func heal(amount: int) -> void:
	hero.maximum=run.max_hp()
	var gained := mini(amount,hero.maximum-hero.hp)
	hero.hp+=gained
	if gained>0:
		effect("text",hero.pos-Vector2(0,hero.height),Color("9dff83"),24,0.95,"+"+str(gained))

func cancel() -> void:
	is_aiming=false

func cast() -> void:
	if cooldown>0 or skill_time>0 or dodge_left>0 or hero.hp<=0:
		return
	if not is_aiming:
		is_aiming=true
		magic.aim(self)
		return
	is_aiming=false
	skill_time=run.hero().duration
	cooldown=run.cooldown()
	hero.attack=0.32
	sound("skill")
	magic.release(self)
	hero.face=magic.direction

func dodge_capacity() -> int:
	return 1+run.growth.rank("tailwind")

func dodge_cooldown() -> float:
	return 1.2-0.3*run.growth.rank("breath")

func dodge(move: Vector2) -> bool:
	if dodge_left>0 or spent>=dodge_capacity() or hero.hp<=0:
		return false
	cancel()
	dodge_count+=1
	dodge_left=DODGE_TIME
	if spent==0:
		recharge=dodge_cooldown()
	spent+=1
	dodge_start=hero.pos
	dodge_direction=move.normalized() if not move.is_zero_approx() else hero.face
	if dodge_direction.is_zero_approx():
		dodge_direction=Vector2.DOWN
	dodge_end=map.ray_end(hero.pos,dodge_direction*STRIDE*DODGE_SPAN)
	hero.face=dodge_direction
	hero.attack=0
	magic.dodge(self,dodge_start,dodge_end)
	sound("dodge")
	return true

func _dodge_tick(dt: float) -> void:
	dodge_left=maxf(0,dodge_left-dt)
	var ratio := 1.0-dodge_left/DODGE_TIME
	var next := dodge_start.lerp(dodge_end,1.0-pow(1.0-ratio,2.0))
	hero.pos=map.ray_end(hero.pos,next-hero.pos)

func clear_space() -> void:
	shots.clear()
	bursts.clear()
	effects.clear()
	reinforcements.clear()
	magic.reset()
	dodge_left=0
	skill_time=0
	lure_left=0
	cancel()

func _stun(z: Actor, seconds: float) -> void:
	if z.kind=="boss":
		return
	z.freeze=seconds
	z.windup=0
	z.charge=0
	z.delay=seconds+0.36
	z.expose=seconds

func shock(origin: Vector2, radius: float, impulse: Vector2, damage: int, freeze: float) -> void:
	for z in enemies:
		if z.hp>0 and z.is_awake and origin.distance_to(z.pos)<radius:
			_stun(z,freeze)
			z.pos=map.slide(z.pos,impulse)
			if impulse!=Vector2.ZERO:
				z.face=impulse.normalized()
			hit(z,damage,true)
	effect("ring",origin,Color("b2f9ff") if impulse!=Vector2.ZERO else Color("ffda51"),radius,0.68)
	sound("tower-chime")

func hit(z: Actor, amount: int, is_skill := false) -> void:
	if z.hp<=0:
		return
	if z.kind=="boss":
		if z.expose>0:
			amount=roundi(amount*1.65)
		elif not is_skill:
			amount=roundi(amount*0.63)
	if not is_skill and z.kind=="door" and z.expose<=0 and z.face.dot(z.pos.direction_to(hero.pos))>0.32:
		amount=maxi(4,roundi(amount*0.25))
		sound("block")
	var old_hp := z.hp
	z.hp=maxi(0,z.hp-amount)
	z.hurt=0.13
	var top := z.pos-Vector2(0,z.height*0.6)
	effect("flash",top,Color("ffe59c"),25,0.19)
	effect("text",top-Vector2(0,z.height*0.45),Color("fff0b4"),19,0.51,str(amount))
	if z.kind=="pot" and old_hp>z.maximum-ARMOR and z.hp<=z.maximum-ARMOR:
		sound("block")
		effect("ring",top,Color("a7e2fa"),63,0.24)
	if z.kind=="boss" and z.hp*2<=z.maximum and not is_called and z.hp>0:
		is_called=true
		for side in [-1,1]:
			# 本轮伤害结算后再让追兵进场，避免同一次大招扫到刚召来的怪。
			reinforcements.append(z.pos+Vector2(271*side,100))
		sound("boss-warning")
	if z.hp==0:
		fallen.append(z)
		if run.growth.rank("finish"):
			bursts.append(z.pos)
		run.kills+=1
		effect("paper",top,Color.WHITE,z.height*0.86,0.72)
		sound("boss-defeat" if z.kind=="boss" else run.hero().sound+"-defeat-0")
	else:
		sound(run.hero().sound+"-hit-0")

func hurt(amount: int) -> void:
	if invulnerable>0 or dodge_left>DODGE_TIME-PROTECTION+0.00001 or hero.hp<=0:
		return
	if run.shields>0:
		run.shields-=1
		sound("block")
		effect("text",hero.pos-Vector2(0,hero.height+12),Color("79e6ff"),21,0.7,"护盾")
	else:
		hero.hp=maxi(0,hero.hp-amount)
		last_hurt=time
		if run.growth.rank("rescue"):
			magic.burst(self,hero.pos,185,true)
		if hero.hp==0 and run.growth.rank("revive") and not run.growth.is_revived:
			run.growth.is_revived=true
			heal(ceili(hero.maximum/2.0))
			sound("flower")
			effect("blossom",hero.pos,Color("ffd78a"),116,0.68)
		sound("player-hurt")
		effect("text",hero.pos-Vector2(0,hero.height+12),Color("ff987e"),21,0.7,"−"+str(amount))
	hero.hurt=0.22
	invulnerable=1.5

func _target(pos: Vector2, radius: float, ignored: Array, cast_radius := INF) -> Actor:
	var best: Actor
	var dist := radius
	for z in enemies:
		if z.hp<=0 or not z.is_awake or ignored.has(z):
			continue
		if cast_radius<INF and hero.pos.distance_to(z.pos)>cast_radius:
			continue
		var d := pos.distance_to(z.pos)
		if d<dist and map.can_see(pos,z.pos):
			best=z
			dist=d
	return best

func reach() -> float:
	return REACH+run.growth.rank("reach")*120

func power() -> int:
	return roundi(hero.power*(1+0.30*run.growth.rank("focus")))

func companion_pos() -> Vector2:
	return map.ray_end(hero.pos,Vector2(-93,28))

func orbit_pos(side: int) -> Vector2:
	return hero.pos+Vector2.RIGHT.rotated(time*4.6)*Vector2(126,95)*side

func _fire() -> void:
	var h := run.hero()
	var g := run.growth
	var z := _target(hero.pos,reach(),[])
	if z!=null and z.pos!=hero.pos:
		hero.face=hero.pos.direction_to(z.pos)
	hero.attack=0.19
	hero.delay=h.gap/(1+g.rank("swift")*0.25)
	var count := 1+g.rank("twin")+2*g.rank("triple")
	var used := []
	for i in count+g.rank("companion"):
		var from := hero.pos if i<count else companion_pos()
		var target := _target(from,reach(),used)
		if target:
			used.append(target)
		elif z and map.can_see(from,z.pos):
			target=z
		var dir := hero.face.rotated([0.0,0.32,-0.32,0.56,0.0][i])
		if dir.is_zero_approx():
			dir=Vector2.DOWN
		shots.append({"pos":from,"start":from,"velocity":dir.normalized()*770,
			"range":reach()+36,"target":target,"power":power() if i<count else ceili(power()*0.65),"age":0.0,"returning":false,
			"curve":i>0,"hits":[],"turns":[],"left":1+int(run.hero_id in [0,3])+g.rank("pierce")})
	sound(h.sound+"-fire-0")

func _powers(dt: float) -> void:
	var g := run.growth
	if g.rank("ward"):
		ward_time-=dt
		if ward_time<=0:
			ward_time=15
			if run.shields==0:
				run.shields=1
				effect("ring",hero.pos,Color("9adfff"),75,0.45)
	if g.rank("pulse"):
		pulse_time-=dt
		if pulse_time<=0:
			pulse_time=5
			magic.pulse(self)
	if g.rank("orbit"):
		orbit_time-=dt
		if orbit_time<=0:
			orbit_time=0.10
			for side in [-1,1]:
				var point := orbit_pos(side)
				if not map.can_see(hero.pos,point):
					continue
				for enemy in enemies:
					if enemy.hp>0 and enemy.is_awake and point.distance_to(enemy.pos)<42+shot_size()*0.42 and map.can_see(point,enemy.pos):
						hit(enemy,ceili(power()*0.45))
	# 连锁爆炸分帧处理，避免递归击杀在同一帧内重复结算。
	var current := bursts
	bursts=[]
	for p in current:
		magic.burst(self,p,146,false)

func _turn(shot: Dictionary) -> void:
	shot.returning=true
	shot.target=null
	shot.hits.clear()
	shot.left=4

# 橘子的抛物线在屏幕空间判定。只比较落点会让武器隔空挡住还在高处的橘子。
static func orange_pos(z: Actor, advance := 0.0) -> Vector2:
	var fraction := clampf(1.0-(z.windup-advance)/z.duration,0,1)
	return z.pos.lerp(z.aim,fraction)-Vector2(0,sin(fraction*PI)*142+45*(1-fraction))

func shot_size() -> float:
	var size: float=[49.0,36.0,36.0,54.0][run.hero_id]
	return size*(1+0.4*run.growth.rank("size"))

func _intercept(p: Vector2, next: Vector2, dt: float) -> void:
	var height := Vector2(0,hero.height*0.45)
	for z in enemies:
		if z.kind!="orange" or z.hp<=0 or z.windup<=0 or not z.is_awake or z.attack_kind!="orange":
			continue
		var before := orange_pos(z)
		var after := orange_pos(z,dt)
		var distance := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,p-height-before,next-height-after)
		if distance.length()>(shot_size()+41)*0.4 or not map.can_see(next,z.pos):
			continue
		z.windup=0
		z.delay=1.45
		effect("flash",after,Color("ffd981"),43,0.35)
		sound("block")

func _projectile(shot: Dictionary, dt: float) -> bool:
	var p: Vector2 = shot.pos
	var target: Actor = shot.target
	if shot.returning:
		# 先沿去程拐点返回，经过打过雷印的敌人，最后再追上移动中的玩家。
		while not shot.turns.is_empty() and p.distance_to(shot.turns[-1])<14:
			shot.turns.pop_back()
		if shot.turns.is_empty() and p.distance_to(hero.pos)<27:
			return false
		var waypoint: Vector2 = hero.pos if shot.turns.is_empty() else shot.turns[-1]
		shot.velocity=p.direction_to(waypoint)*865
	elif target!=null and target.hp>0 and target.is_awake and (not shot.curve or shot.age>0.10):
		shot.velocity=p.direction_to(target.pos)*770
	shot.age+=dt
	var next: Vector2 = p+shot.velocity*dt
	if shot.returning and not shot.turns.is_empty() and p.distance_to(shot.turns[-1])<=865*dt:
		next=shot.turns[-1]
	if not map.can_see(p,next):
		if not shot.returning and run.hero_id==0:
			_turn(shot)
			return true
		effect("flash",p-Vector2(0,55),Color("ffeaa8"),18,0.2)
		return false
	_intercept(p,next,dt)
	shot.pos=next
	for z in enemies:
		if z.hp<=0 or not z.is_awake or shot.hits.has(z):
			continue
		var radius := (71.0 if z.kind=="boss" else 36.0)*(1+0.4*run.growth.rank("size"))
		if run.hero_id==3:
			radius+=shot_size()*0.10
		if Geometry2D.get_closest_point_to_segment(z.pos,p,next).distance_to(z.pos)>radius or not map.can_see(next,z.pos):
			continue
		if not shot.returning and run.hero_id==0:
			shot.turns.append(z.pos)
		magic.on_hit(self,z,shot)
		if run.growth.rank("sip"):
			sip_hits+=1
			if sip_hits>=10:
				sip_hits=0
				heal(8)
		shot.hits.append(z)
		shot.left-=1
		if shot.left<=0:
			if not shot.returning and run.hero_id==0:
				_turn(shot)
				break
			return false
		if not shot.returning:
			shot.target=_target(next,265,shot.hits)
	shot.range-=dt*770.0
	if shot.range<=0 and not shot.returning:
		if run.hero_id!=0:
			return false
		_turn(shot)
	return shot.age<2.15

func _telegraph(z: Actor, kind: String, point: Vector2, delay := 1.0) -> void:
	z.attack_kind=kind
	z.aim=point
	z.takeoff=z.pos
	z.duration=delay
	z.windup=delay
	z.face=z.pos.direction_to(point)
	z.attack_count+=1
	if z.kind=="boss":
		sound("boss-warning")

static func radius(kind: String) -> float:
	match kind:
		"stomp","echo": return 212.0
		"orange": return 91.0
		"frog": return 116.0
		"dash": return 46.0
		"rush": return 80.0
	return 61.0

func _resolve(z: Actor) -> void:
	var kind := z.attack_kind
	var size := radius(kind)
	z.attack=0.21
	z.delay=1.45
	if kind=="dash" or kind=="rush":
		z.charge=0.52
		return
	if kind=="frog":
		z.pos=z.aim
	if z.stage==Defense.SIEGE and guard.active() and z.aim.distance_to(guard.center)<=size:
		guard.damage(z.power,self)
	elif z.aim.distance_to(hero.pos)<=size and map.can_see(z.aim,hero.pos):
		hurt(z.power)
	effect("ring",z.aim,Color("ff8047"),size,0.29)
	if kind=="stomp" and z.hp*2<=z.maximum:
		_telegraph(z,"echo",z.pos,1.05)
		z.attack_count-=1
	elif z.kind=="boss":
		z.delay=0.48

func _dash(z: Actor, dt: float) -> void:
	z.charge=maxf(0,z.charge-dt)
	var before := z.pos
	z.pos=map.slide(z.pos,z.takeoff.lerp(z.aim,1.0-z.charge/0.52)-z.pos)
	if Geometry2D.get_closest_point_to_segment(hero.pos,before,z.pos).distance_to(hero.pos)<radius(z.attack_kind) and map.can_see(z.pos,hero.pos):
		hurt(z.power)
	if z.charge<=0:
		z.expose=3 if z.kind=="boss" else 0.57
		z.delay=z.expose+0.25

func _navigate(z: Actor, to: Vector2, dt: float, speed: float) -> void:
	var direction := z.pos.direction_to(to)
	if not map.can_see(z.pos,to,Terrain.BODY):
		if z.path_timer<=0 or z.pos.distance_to(z.next)<18:
			var points := map.path(z.pos,to)
			z.next=map.ahead(z.pos,points,17)
			z.path_timer=0.34+rng.randf()*0.1
		direction=z.pos.direction_to(z.next)
	var separate := Vector2.ZERO
	for other in enemies:
		if other==z or not other.is_awake:
			continue
		var d := z.pos.distance_to(other.pos)
		var space := (z.height+other.height)*0.27
		if d<space:
			if d<0.1:
				separate+=Vector2.RIGHT.rotated(rng.randf()*TAU)
			else:
				separate+=other.pos.direction_to(z.pos)*(1.0-d/space)
	var motion := (direction+separate*1.2).limit_length(1.0)*speed*dt
	var next := map.slide(z.pos,motion)
	if next.distance_squared_to(z.pos)<0.01:
		z.idle+=dt
		if z.idle>0.48:
			next=map.slide(z.pos,z.pos.direction_to(map.safe(z.pos))*speed*dt)
	else:
		z.idle=0
	z.step(next)

func _enemy(z: Actor,dt: float) -> void:
	z.tick(dt)
	if z.burn>0:
		z.burn-=dt
		z.burn_tick-=dt
		if z.burn_tick<=0:
			z.burn_tick=0.5
			hit(z,5)
	if z.freeze>0 or z.hp<=0:
		return
	if z.charge>0:
		_dash(z,dt)
		return
	if z.windup>0:
		z.windup=maxf(0,z.windup-dt)
		if z.windup<=0:
			_resolve(z)
		return
	if z.kind in ["boss","runner"] and z.expose>0:
		return
	var target := hero.pos
	if z.stage==Defense.SIEGE and guard.active():
		target=guard.center
	elif lure_left>0 and z.kind!="boss" and z.pos.distance_to(lure)<617:
		target=lure
	var distance := z.pos.distance_to(target)
	if target==lure and distance<55:
		return
	var visible := map.can_see(z.pos,target,Vector2.ZERO,z.kind=="frog")
	var direction := z.pos.direction_to(target)
	if z.delay<=0 and visible:
		match z.kind:
			"boss":
				if z.attack_count%2==0 and distance<233:
					_telegraph(z,"stomp",z.pos,1.22)
					return
				if z.attack_count%2!=0 and distance<476:
					var end := map.ray_end(z.pos,direction*535)
					_telegraph(z,"rush",end,1.14)
					return
			"runner":
				if distance<305:
					_telegraph(z,"dash",map.ray_end(z.pos,direction*351))
					return
			"orange","frog":
				if distance<385:
					_telegraph(z,z.kind,target,1.18)
					return
			_:
				if distance<69:
					_telegraph(z,"swipe",target,1.0)
					return
	var speed := z.speed*(0.6-run.growth.rank("frost")*0.08 if z.chill>0 and z.kind!="boss" else 1.0)
	for other in enemies:
		if other.kind=="drum" and other!=z and other.is_awake and other.freeze<=0 and z.pos.distance_to(other.pos)<275:
			speed*=1.38
			break
	if z.kind=="door" and z.expose>0:
		return
	var stop := 43.0
	if z.kind=="orange":
		stop=264
	if z.kind=="boss":
		stop=105
	if distance>stop or not visible:
		_navigate(z,target,dt,speed)
	elif z.attack<=0:
		z.face=direction

func stride_length(dt: float, is_fire: bool, is_running: bool) -> float:
	return run.speed()*dt*(1.48 if is_running and not is_fire else 1.0)

func update(dt: float, movement: Vector2, is_fire: bool, is_running: bool) -> void:
	time+=dt
	invulnerable=maxf(0,invulnerable-dt)
	cooldown=maxf(0,cooldown-dt)
	lure_left=maxf(0,lure_left-dt)
	hero.tick(dt)
	if spent>0:
		recharge=maxf(0,recharge-dt)
		if recharge==0:
			spent-=1
			if spent>0:
				recharge=dodge_cooldown()
	if dodge_left>0:
		_dodge_tick(dt)
	elif movement.length_squared()>0.0001:
		hero.step(map.slide(hero.pos,movement.limit_length(1.0)*STRIDE*stride_length(dt,is_fire,is_running)))
	if is_fire and hero.delay<=0 and dodge_left==0:
		_fire()
	_powers(dt)
	magic.update(self,dt)
	for j in range(shots.size()-1,-1,-1):
		if not _projectile(shots[j],dt):
			shots.remove_at(j)
	for point in reinforcements:
		spawn("runner",point,11)
	reinforcements.clear()
	for j in range(enemies.size()-1,-1,-1):
		var z := enemies[j]
		if z.hp<=0:
			enemies.remove_at(j)
		elif z.is_awake:
			_enemy(z,dt)
	for j in range(effects.size()-1,-1,-1):
		effects[j].life-=dt
		if effects[j].life<=0:
			effects.remove_at(j)

extends RefCounted

const Field := preload("res://game/expedition/field.gd")
const Foe := preload("res://game/expedition/foe.gd")
const Weapons := preload("res://game/expedition/weapons.gd")

static func split(b, leader: Foe) -> void:
	leader.reveal=0
	var positions: Array=b.field.arrivals(b.plan,leader.attack_count+6,b.hero.pos,5)
	for i in 2:
		var pt: Vector2=positions.pop_back()
		if pt.distance_to(leader.pos)<130:
			pt=positions.pop_back()
		b.spawn("frog",pt)

static func _target(b, z: Foe) -> Vector2:
	if z.is_breaker and b.is_defending:
		return b.field.post
	if z.is_leader and b.plan.story==0 and z.attack_count%2==0:
		return b.machine if b.machine!=b.field.lever else b.field.fruit
	if not z.is_leader and not z.is_elite and b.signal_time>0 and (not b.hints.has("lure") or z.serial<=2):
		return b.lure
	return b.hero.pos

static func _walk(b, z: Foe, point: Vector2, dt: float) -> void:
	var field: Field=b.field
	var goal := point
	if z.is_breaker and b.is_defending:
		goal+=(z.pos-goal).normalized()*65
	if field.can_see(z.pos,goal,Field.BODY):
		z.next=goal
	elif z.path_timer<=0 or z.pos.distance_to(z.next)<8:
		var route := field.path(z.pos,goal)
		z.next=field.ahead(z.pos,route)
		z.path_timer=0.28+0.02*(z.serial%4)
	var heading := ((z.next-z.pos)/Field.PLANE).normalized()
	for other: Foe in b.enemies:
		if other==z or other.hp<=0:
			continue
		var diff := (z.pos-other.pos)/Field.PLANE
		if diff.length()<62:
			heading+=diff.normalized()*(1.0-diff.length()/62)*1.25
	var speed := z.speed*(0.7 if z.chill>0 else 1.0)
	z.step(field.slide(z.pos,heading.limit_length()*Field.PLANE*speed*dt))

static func _pattern(b, z: Foe) -> String:
	if z.is_fake:
		return "bomb"
	if z.is_drummer:
		return "beat"
	if z.is_leader:
		match b.plan.story:
			0: return "dash" if z.attack_count%2==0 else "swipe"
			1: return "beat"
			2: return "dash" if z.attack_count%3==1 else "swipe"
			3: return "bomb"
			4: return "dash" if z.attack_count%2==1 or z.is_second else "stomp"
	if z.is_elite:
		if z.kind=="drum" and z.calls<2 and z.attack_count%3==0:
			return "call"
		if z.kind in ["pot","door"] and z.attack_count%2==0:
			return "dash"
	if z.kind=="orange":
		return "throw"
	if z.kind=="runner" and not z.is_breaker:
		return "dash"
	return "swipe"

static func _aim(b, z: Foe, target: Vector2) -> void:
	var dir := (target-z.pos).normalized()
	if not dir.is_zero_approx():
		z.face=dir
	z.aim=target
	match z.attack_kind:
		"stomp":
			z.aim=z.pos
			z.radius=263
		"beat":
			z.radius=171 if z.attack_count%3==2 else 134
		"bomb": z.radius=121
		"throw": z.radius=103
		"dash":
			z.radius=62 if z.is_leader else 47
			var length := 650 if z.is_leader else 475
			if z.kind=="runner":
				z.radius=37
				length=roundi(151.0/(dir/Field.PLANE).length()) if not dir.is_zero_approx() else 0
			if z.is_leader and b.plan.story==0:
				length=ceili(z.pos.distance_to(target))+20
			z.aim=b.field.ray_end(z.pos,dir*length)
		"swipe":
			z.reach=166 if z.is_leader else (126 if z.is_elite else 102)
			z.angle=1.17 if z.is_leader else 0.91

static func _hit(b, z: Foe) -> void:
	z.delay=(2.05 if b.plan.is_family else 1.65) if z.is_leader else 1.35
	z.attack=0.24
	z.attack_count+=1
	if z.attack_kind=="call":
		z.calls+=1
		var pts: Array=b.field.arrivals(b.plan,12+z.calls,b.hero.pos,2)
		for p in pts:
			b.spawn("walker",p)
		return
	if z.attack_kind=="dash":
		z.dash_end=z.aim
		z.charge=0.23 if z.kind=="runner" else 0.38
		z.is_charging=true
		return
	if z.is_breaker and b.is_defending and z.in_danger(b.field.post):
		if b.hints.get("fuse",false):
			b.hints.erase("fuse")
			b.message("保险丝保住了哨塔！")
			return
		b.tower_hp=maxi(0,b.tower_hp-12)
		b.fx("hit",b.field.post,b.field.post,0.4,12)
		return
	if z.attack_kind=="beat":
		z.delay=0.70 if b.plan.is_family else 0.43
		if z.attack_count%3==0:
			z.delay=2.1
			if Field.area_distance(z.aim,b.machine)<=z.radius+48:
				b.ring_bell(z)
				return
	if z.attack_kind=="bomb" and z.is_leader and z.attack_count%4==0 and z.reveal>=2:
		split(b,z)
	if z.attack_kind!="swipe":
		b.fx("burst",z.aim,z.aim,0.32,z.radius)
	if not z.hits_at(b.field,b.hero.pos):
		return
	if z.attack_kind in ["throw","bomb"] and b.wind>0:
		b.wind=0
		b.strike(z,Weapons.base(b)*0.1*(b.kit.rank("风幕")-1))
		b.message("风幕挡住了飞弹")
		return
	# 鼓手连续三拍。亲子模式前两拍提醒孩子往钟边走，第三拍仍可以用金钟化解。
	var damage := z.power
	if b.plan.is_family and z.is_leader and z.attack_kind=="beat":
		damage=7 if z.attack_count%3==0 else 4
	b.hurt(damage,z.pos,52 if z.attack_kind=="swipe" else 24,z.attack_kind=="throw")

static func _charge(b, z: Foe, dt: float) -> void:
	var from := z.pos
	z.step(z.pos.lerp(z.dash_end,minf(1.0,dt/maxf(z.charge,0.001))))
	z.charge-=dt
	var contact := Geometry2D.get_closest_point_to_segment(b.hero.pos/Field.PLANE,from/Field.PLANE,z.pos/Field.PLANE)
	if z.is_charging and contact.distance_to(b.hero.pos/Field.PLANE)<=z.radius:
		b.hurt(z.power,from,48 if z.kind=="runner" else 92)
		z.is_charging=false
	if z.charge>0:
		return
	z.charge=0
	if z.kind=="runner":
		z.stagger=0.62 if z.is_charging else 0.24
		z.is_charging=false
		return
	if z.is_leader and b.plan.story==4 and z.hp*2<=z.maximum and not z.is_second:
		z.is_second=true
		z.delay=0.18
		b.voice="echo"
		return
	if z.is_second:
		z.attack_count+=1
	z.is_second=false
	var hit_wall: bool=not b.field.free_at(z.pos+z.face*24)
	if hit_wall and z.kind=="pot" and z.is_guarded:
		z.is_guarded=false
		b.message("锅帽掉了，正面也能打！")
	z.expose=2.7 if hit_wall else 1.65
	z.stagger=1.2 if hit_wall else 0.55
	z.delay=z.expose
	if z.is_leader and b.plan.story==0 and b.machine!=b.field.lever and z.pos.distance_to(b.machine)<115:
		b.machine=b.field.lever
		z.expose=3.6
		z.stagger=2.5
		b.message("撞到空筐了，快出手！")
	if z.is_leader and b.plan.story==4:
		b.voice="exposed"

static func lock_seconds(plan, kind: String) -> float:
	if not plan.town:
		return 0.3
	if kind=="stomp":
		return 1.1 if plan.is_family else 0.86
	if plan.is_family and kind in ["beat","bomb"]:
		return 0.82
	return 0.63 if plan.is_family else 0.48

static func update(b, z: Foe, dt: float) -> void:
	var thaw := z.freeze>0
	z.update_timers(dt)
	if thaw and z.freeze<=0:
		Weapons.shatter(b,z)
	Weapons.burn(b,z,dt)
	if z.hp<=0 or z.stagger>0 or z.freeze>0:
		return
	if z.charge>0:
		_charge(b,z,dt)
		return
	var point := _target(b,z)
	if z.windup>0:
		# 预警落地后留够最慢的爸爸走出投掷圈，不必每次都闪避。
		var lock: float=b.Enemy.lock_seconds(b.plan,z.attack_kind)
		if z.windup>lock:
			_aim(b,z,point)
		z.windup=maxf(0,z.windup-dt)
		if z.windup==0:
			_hit(b,z)
		return
	var d := Field.area_distance(z.pos,point)
	var kind := _pattern(b,z)
	var limit: float={"swipe":142 if z.is_leader else 90,"dash":138 if z.kind=="runner" else 610,"throw":530,"stomp":232,"beat":560,"bomb":570,"call":750}[kind]
	# 投手绕过围栏再起手。亲子模式在最短的弯刀射程内停下，守在乡亲身边也能还击。
	if kind=="throw" and b.plan.town and b.plan.is_family:
		limit=415.0
	var sight: bool=kind in ["bomb","call"] or (kind=="throw" and not b.plan.town) or b.field.can_see(z.pos,point)
	if z.is_breaker and b.is_defending:
		sight=true
	if d>limit or not sight:
		_walk(b,z,point,dt)
	elif z.delay<=0:
		z.attack_kind=kind
		z.duration=1.0 if z.is_elite or z.is_leader else 0.8
		if b.plan.town and (z.is_leader or z.is_elite or z.is_fake):
			z.duration=1.35 if b.plan.is_family else 1.12
		z.windup=z.duration
		_aim(b,z,point)
		if z.is_leader:
			b.sounds.append("boss-warning")
			if b.plan.story==4:
				b.voice="stomp" if kind=="stomp" else "rush"
	elif d>83 and kind=="swipe":
		_walk(b,z,point,dt)


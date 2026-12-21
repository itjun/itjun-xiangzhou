extends RefCounted

const Field := preload("res://game/expedition/field.gd")
const Foe := preload("res://game/expedition/foe.gd")
const Kit := preload("res://game/expedition/loadout.gd")
const C := preload("res://game/catalog.gd")

# 基础伤害按每次出手计。竹筒焰每 0.1 秒结算半秒伤害的五分之一。
const POWER := [21.0,21.0,30.0,49.0,28.5,35.4,19.3,12.3]
const GAP := [0.76,0.4,0.47,0.76,0.39,0.1,0.32,0.4]
const REACH := [484,635,530,248,570,318,458,389]
const SPELL := [165,118,127,150]
# 每种攻击覆盖的目标数不同，穿透、扇扫和大招对后续目标分配不同伤害。
const FOLLOW := [0.46,1.0,1.0,0.195,1.0,0.255,0.60,0.35]
const AREA := [0.43,0.59,1.17,0.76,0.26,0.39,0.59,0.49]
# 熟练度另外加强大招的次目标伤害，补偿直击不穿透、火种多在单体上结算等差异。
const WAVE_GAIN := [0.075,0.119,0.131,0.068,0.138,0.111,0.115,0.069]

static func base(b) -> float:
	return POWER[b.kit.weapon]*(1+0.10*b.kit.mastery+0.05*int(10 in b.kit.homes)+0.13*int(b.kit.enhanced))

static func reach(b) -> float:
	return REACH[b.kit.weapon]*(1+0.08*b.kit.rank("长柄"))

static func _spark(b, z: Foe) -> void:
	z.mark=0
	b.strike(z,base(b)*0.5)
	var hit := [z]
	var at := z.pos
	var jumps := 2 if b.kit.rank("跳火") else 1
	for i in jumps:
		var to: Foe=b.nearest(at,283,hit)
		if not to:
			if hit.size()==1:
				b.strike(z,base(b)*0.2*(1+b.kit.skill_factor("跳火") if jumps==2 else 1))
			break
		b.fx("arc",at,to.pos,0.24)
		b.strike(to,base(b)*0.5*(b.kit.skill_factor("跳火") if i>0 else 1.0))
		hit.append(to)
		at=to.pos
	if jumps==2 and b.kit.owns("旧铜线") and b.wire<=0:
		z.mark=4
		b.wire=3

static func shatter(b, z: Foe) -> void:
	z.freeze=0
	z.cold=0
	b.fx("ice",z.pos,z.pos,0.35,110)
	if b.kit.rank("碎晶"):
		var value: float=POWER[b.kit.weapon]*b.kit.skill_factor("碎晶")
		if z.is_leader:
			b.strike(z,2*value)
		else:
			var hit := [z]
			for i in 2:
				var to: Foe=b.nearest(z.pos,250,hit)
				if not to:
					break
				hit.append(to)
				b.fx("shard",z.pos,to.pos,0.25)
				b.strike(to,0.5*value*z.ice_factor)
	if b.kit.owns("碎冰哨") and b.whistle<=0 and b.whistle_shield<8:
		b.kit.protect(4)
		b.whistle=12
		b.whistle_shield+=4

static func _wall(b, z: Foe) -> void:
	z.pushes=0
	z.bounce_wait=1
	b.fx("wind",z.pos,z.pos,0.28,78)
	if b.kit.rank("回风"):
		b.strike(z,POWER[b.kit.weapon]*(1.5 if z.is_leader else 0.5)*b.kit.skill_factor("回风"))
	if b.kit.owns("风车叶") and b.leaf<=0:
		b.cooldown=maxf(0,b.cooldown-(2 if z.is_leader else 1))
		b.leaf=4

static func _crack(b, z: Foe) -> void:
	if z.crack_wait>0 or z.cracks>=2 and z.crack_lock>0:
		return
	z.cracks+=1
	z.crack_wait=1
	if z.cracks<3:
		return
	z.cracks=0
	z.crack_lock=6
	z.break_time=3
	b.message("破防了！三秒内多打四分之一",1.5)
	if b.kit.hero_id==1:
		shatter(b,z)
	else:
		_wall(b,z)

static func _frost(b, z: Foe, amount: int, hammer := false) -> void:
	if z.freeze>0:
		shatter(b,z)
		return
	z.cold+=amount
	z.chill=1.3
	if z.cold>=3:
		z.cold=0
		if z.is_leader:
			_crack(b,z)
		elif hammer:
			shatter(b,z)
		else:
			z.freeze=1.0

static func _push(b, z: Foe, force: float, cross := false, focus := Vector2.ZERO) -> void:
	if z.is_leader:
		_crack(b,z)
		return
	var motion: Vector2=(z.pos-b.hero.pos).normalized()*force
	if focus!=Vector2.ZERO:
		# 双风朝实际交点合拢，近处的两股风不会把目标接连推远。
		motion=(focus-z.pos).limit_length(force)
	var landing: Vector2=b.field.ray_end(z.pos,motion)
	var hit_wall := z.pos.distance_to(landing)<motion.length()-1
	# 锁定预警后不让风推挪走判定起点，挤压次数仍算。
	if z.charge<=0 and (z.windup==0 or z.windup>b.Enemy.lock_seconds(b.plan,z.attack_kind)):
		z.step(landing)
	else:
		hit_wall=false
	z.pushes+=1
	if z.bounce_wait<=0 and (cross or hit_wall or z.pushes>=3):
		_wall(b,z)

static func _ignite(b,z: Foe) -> void:
	z.burn=3
	if b.kit.rank("余烬"):
		if z.ember_wait<=0:
			b.strike(z,POWER[b.kit.weapon]*0.2*b.kit.skill_factor("余烬"))
			z.ember_wait=1
		if z.ash<=0:
			z.ash_wait=1
		z.ash=2.01

static func burn(b, z: Foe, dt: float) -> void:
	if z.burn<=0 and z.ash<=0:
		return
	if z.ash>0:
		z.ash_wait-=dt
		if z.ash_wait<=0.0001:
			z.ash_wait+=1
			b.strike(z,POWER[b.kit.weapon]*0.2*b.kit.skill_factor("余烬"))
		z.ash=maxf(0,z.ash-dt)
	if z.burn>0 and z.is_leader and b.kit.owns("陶火盆"):
		z.fire_age+=dt
		if z.fire_age>=3.0-0.0001:
			b.strike(z,POWER[b.kit.weapon]*0.9)
			z.fire_age=0
	z.burn=maxf(0,z.burn-dt)
	if z.burn<=0:
		z.fire_age=0

static func _contact(b, z: Foe, strike_id: int, first: bool, scale := 1.0, returning := false, cross := false, focus := Vector2.ZERO) -> void:
	var k: Kit=b.kit
	var damage: float=base(b)*scale*(1.0 if first else FOLLOW[k.weapon])
	var main := damage*(1+0.1*k.rank("磨刃"))
	if first and k.upgrade=="集中":
		main+=POWER[k.weapon]*scale*0.2
	if k.weapon!=5 or strike_id%5==1:
		z.hits+=1
		if k.upgrade=="扩散" and z.hits%3==0:
			# 按目标实际吃到的标准直击计算，扇扫的边缘和连喷都不会多算整击。
			var value: float=POWER[k.weapon]*(1.0 if first else FOLLOW[k.weapon])
			var struck := [z]
			for i in 2:
				var target: Foe=b.nearest(z.pos,245,struck)
				if not target:
					break
				struck.append(target)
				b.strike(target,value*0.75)
				b.fx("arc",z.pos,target.pos,0.16)
			if struck.size()==1:
				b.strike(z,value*0.3)
	match k.weapon:
		0,1:
			var detonate := returning if k.weapon==0 else strike_id%3==2
			if z.mark>0 and (detonate or k.weapon==1 or k.owns("旧铜线")):
				_spark(b,z)
			elif detonate and k.weapon==0:
				z.mark=4
			if not detonate:
				z.mark=4
		2,3:
			z.ice_factor=1.0 if first else FOLLOW[k.weapon]
			_frost(b,z,2 if k.weapon==3 else 1,k.weapon==3)
			if b.plan.town and k.weapon==2:
				# 雪花落下时分出两枚小冰屑，让爸爸不必每波都等大招。
				var touched := [z]
				for i in 2:
					var near: Foe=b.nearest(z.pos,214,touched)
					if not near:
						break
					touched.append(near)
					b.fx("shard",z.pos,near.pos,0.18)
					b.strike(near,damage*0.43)
		4:
			_ignite(b,z)
			var splashed := [z]
			for i in 2:
				var next: Foe=b.nearest(z.pos,174,splashed)
				if not next:
					break
				splashed.append(next)
				b.strike(next,damage*0.5)
			b.fx("fire",z.pos,z.pos,0.31,114)
		5:
			if strike_id%5==1:
				if first:
					_ignite(b,z)
				else:
					z.burn=3
		6,7:
			_push(b,z,36 if k.weapon==6 else 26,cross,focus)
	b.strike(z,main)

static func _launch(b, target: Foe) -> void:
	var k: Kit=b.kit
	var origin: Vector2=b.hero.pos
	var axis := ((target.pos-origin)/Field.PLANE).normalized()
	if axis.is_zero_approx():
		axis=Vector2.RIGHT
	b.combo+=1
	b.hero.attack=0.3 if k.weapon==3 else 0.15
	b.hero.face=axis*Field.PLANE
	var speed_bonus := k.rank("快手")*0.06
	if k.owns("小发条") and b.wave==1 and b.time<6.2:
		speed_bonus+=0.12
	b.fire_cd+=GAP[k.weapon]/(1.0+minf(0.35,speed_bonus))
	if k.weapon!=5 or b.combo%5==1:
		b.sounds.append(C.HEROES[k.hero_id].sound+"-fire-0")
	var reach_now := reach(b)
	if k.weapon in [3,5]:
		var spray := k.weapon==5
		var opening := 1.18 if spray else 1.28
		var can_push: bool=spray and b.spray<=0
		var pushed := false
		var hit := [target]
		for z: Foe in b.enemies:
			if z==target or z.hp<=0:
				continue
			var offset := (z.pos-origin)/Field.PLANE
			if offset.length()<=reach_now and absf(axis.angle_to(offset))<=opening and b.field.can_see(origin,z.pos):
				hit.append(z)
		for z: Foe in hit:
			var value := 0.2 if spray else 1.0
			if spray and b.heat>=2 and (z!=target or Field.area_distance(origin,z.pos)>146):
				value*=0.9
			_contact(b,z,b.combo,z==target,value)
			# 只在近身时花掉推退机会。远端起喷不会把目标推出射程。
			if can_push and not z.is_leader and not z.is_elite and z.hp>0 and z.charge<=0 and Field.area_distance(z.pos,origin)<=190 and (z.windup==0 or z.windup>b.Enemy.lock_seconds(b.plan,z.attack_kind)):
				pushed=true
				z.step(b.field.slide(z.pos,(z.pos-origin).normalized()*83))
				if z.windup>0.30:
					z.windup=0
					z.delay=0.28
		if pushed:
			b.spray=3
		b.fx("spray" if spray else "hammer",origin,origin+axis*Field.PLANE*reach_now,0.13 if spray else 0.30,opening)
		return
	var count := 2 if k.weapon==7 else 1
	for i in count:
		var off := Vector2.ZERO
		var aim := axis
		var focus := Vector2.ZERO
		if k.weapon==7:
			# 贴身收扇。贴墙时只收窄被挡住的一侧，两道风都从看得见的地方起飞。
			var crossing := clampf(Field.area_distance(origin,target.pos),24,reach_now)
			off=axis.orthogonal()*minf(54,crossing*0.6)*(1 if i else -1)
			while not off.is_zero_approx():
				var start := origin+off*Field.PLANE
				if b.field.can_see(origin,start) and b.field.can_see(start,target.pos):
					break
				off=off*0.5 if off.length()>12 else Vector2.ZERO
			focus=origin+axis*crossing*Field.PLANE
			aim=(axis*crossing-off).normalized()
		var v: float=[1010,1460,1100,0,950,0,1230,1260][k.weapon]
		b.shots.append({"p":origin+off*Field.PLANE,"v":aim*Field.PLANE*v,"focus":focus,
			"left":reach_now,"id":b.combo,"returning":false,"hit":[],"age":0.0,"kind":k.weapon})

# 飞来骨回程略向沿途带印的敌人弯折。目标必须在归途上，不能穿墙或绕到身后。
static func _return_path(b, shot: Dictionary, home: Vector2) -> Vector2:
	if home.length_squared()<64*64:
		return home
	var target := home
	var nearest := 1.0
	for z: Foe in b.enemies:
		if z.mark<=0 or z.hp<=0 or z.serial in shot.hit:
			continue
		var delta := (z.pos-Vector2(shot.p))/Field.PLANE
		var along := delta.dot(home)/home.length_squared()
		if along<=0 or along>nearest or delta.distance_to(home*along)>107:
			continue
		if b.field.can_see(shot.p,z.pos):
			target=delta
			nearest=along
	return target

static func _projectiles(b, dt: float) -> void:
	for shot in b.shots.duplicate():
		shot.age+=dt
		var back: bool=shot.returning
		var origin: Vector2=shot.p
		if back:
			var delta: Vector2=(b.hero.pos-origin)/Field.PLANE
			shot.v=_return_path(b,shot,delta).normalized()*1350*Field.PLANE
			shot.left=delta.length()
		var length: float=(shot.v/Field.PLANE).length()
		var end: Vector2=origin+shot.v*minf(dt,shot.left/maxf(1,length))
		var blocked: bool=not b.field.can_see(origin,end)
		if not blocked:
			for z: Foe in b.enemies:
				if z.hp<=0 or z.serial in shot.hit:
					continue
				var point := Geometry2D.get_closest_point_to_segment(z.pos/Field.PLANE,origin/Field.PLANE,end/Field.PLANE)
				var radius := 48 if z.is_leader else (38 if shot.kind in [6,7] else 34)
				if point.distance_to(z.pos/Field.PLANE)>radius:
					continue
				var cross := false
				if shot.kind==7:
					cross=z.fan_hit==shot.id
					z.fan_hit=shot.id
				_contact(b,z,shot.id,shot.hit.is_empty(),1.0,back,cross,shot.focus)
				shot.hit.append(z.serial)
				if shot.kind in [2,4] or shot.kind==1 and shot.id%3!=0:
					shot.left=0
					break
			shot.p=end
		shot.left-=length*dt
		if blocked or shot.left<=0 or shot.age>1.45:
			if shot.kind==0 and not back:
				shot.returning=true
				shot.hit.clear()
			else:
				b.shots.erase(shot)

static func land(b) -> void:
	var k: Kit=b.kit
	if k.rank("雷步"):
		var hit := []
		for i in 2:
			var z: Foe=b.nearest(b.hero.pos,236,hit)
			if not z:
				break
			z.mark=4
			if hit.is_empty() and k.rank("雷步")>1:
				b.strike(z,base(b)*0.1*(k.rank("雷步")-1))
			b.fx("arc",b.hero.pos,z.pos)
			hit.append(z)

# 亲子模式下瞄到的追兵也在大招范围里。按钮、命中判定和脚下的特效共用此距离。
static func cast_radius(b) -> float:
	var radius := spell_radius(b.kit.hero_id)
	if b.plan.town and b.plan.is_family:
		return maxf(radius,reach(b))
	return radius

static func can_cast(b) -> bool:
	if b.cooldown>0 or b.dodge>0 or b.is_cleared or b.meal>0:
		return false
	return b.nearest(b.hero.pos,cast_radius(b),[],false)!=null

static func cast(b) -> void:
	if b.cooldown>0 or b.dodge>0 or b.is_cleared or b.meal>0:
		return
	if b.plan.town:
		if not can_cast(b):
			b.message("靠近追兵再放大招",0.9)
			return
	elif not b.is_aiming:
		b.is_aiming=true
		return
	b.is_aiming=false
	var k: Kit=b.kit
	b.cooldown=C.HEROES[k.hero_id].cd
	if b.plan.town:
		b.cooldown=b.plan.COOLDOWNS[k.hero_id]-(0.4 if 7 in k.homes else 0.0)
	if b.is_first_spell and k.owns("铜齿轮"):
		b.cooldown-=2.0
	if b.plan.town and b.is_first_spell and b.hints.get("pendulum",false):
		b.cooldown-=2.0
	b.voice="skill"+str(k.hero_id)
	b.sounds.append("skill")
	var origin: Vector2=b.hero.pos
	var count: int=[4,2,5,3][k.hero_id]
	var value: float=SPELL[k.hero_id]*(1.0+k.mastery*0.08)/count
	if b.plan.town:
		value*=b.plan.COOLDOWNS[k.hero_id]/C.HEROES[k.hero_id].cd
	if b.hints.get("quick",false):
		b.cooldown=maxf(2.5,b.cooldown-2.0)
		b.hints.erase("quick")
	if b.is_first_spell and b.hints.has("鼓劲"):
		value*=1.15
	b.is_first_spell=false
	if k.rank("合流"):
		var first := true
		for z: Foe in b.enemies:
			if Field.area_distance(origin,z.pos)<=cast_radius(b):
				if z.is_leader:
					_crack(b,z)
				else:
					z.step(b.field.slide(z.pos,(origin-z.pos)*0.48))
				if first:
					b.strike(z,base(b)*0.1*(k.rank("合流")-1))
					first=false
	for i in count:
		b.pending_skill.append({"at":origin,"wait":i*0.17,"power":value,"index":i,"last":i==count-1})

static func spell_radius(id: int) -> float:
	return [528.0,372.0,442.0,488.0][id]

static func _pulse(b, event: Dictionary) -> void:
	var k: Kit=b.kit
	var origin: Vector2=b.hero.pos if b.plan.town else event.at
	var radius := cast_radius(b)
	var first := true
	for z: Foe in b.enemies:
		if z.hp<=0 or Field.area_distance(origin,z.pos)>radius:
			continue
		var power: float=event.power
		match k.hero_id:
			0:
				b.fx("arc",origin,z.pos,0.18)
				if event.last and k.rank("追雷"):
					if z.mark>0:
						_spark(b,z)
					power*=1.0+0.5*k.skill_factor("追雷")
			1:
				_frost(b,z,1)
			2:
				if k.rank("花开") and z.burn>0 and event.index==0:
					z.burn=0
					power+=base(b)*k.skill_factor("花开")
				b.fx("fire",z.pos,z.pos,0.26,72)
			3:
				_push(b,z,21)
		var spread: float=AREA[k.weapon]
		if b.plan.town and k.weapon==2:
			spread=0.58
		b.strike(z,power if first else power*(spread+WAVE_GAIN[k.weapon]*[0.0,1.0,2.2,4.2,4.6,5.0,5.4,5.8,6.2,6.6,7.0][k.mastery]))
		first=false
	if event.last and k.rank("雪垒") and b.snow_shields<2:
		k.protect(roundi(8*k.skill_factor("雪垒")))
		b.snow_shields+=1
	if event.index==0:
		b.fx(["thunder","ice","flame","wind"][k.hero_id],origin,origin,0.55,radius)

static func update(b, dt: float, fire: bool) -> void:
	var k: Kit=b.kit
	if b.fire_cd>0:
		b.fire_cd-=dt
	if fire and b.fire_cd<=0.00001:
		var target: Foe=b.nearest(b.hero.pos,reach(b))
		if b.is_defending:
			# 射线没有被挡住时，优先瞄准已经靠近哨塔的拆塔怪。
			var closest := 315.0
			for z: Foe in b.enemies:
				if not z.is_breaker or z.hp<=0 or Field.area_distance(z.pos,b.hero.pos)>reach(b):
					continue
				var gap := Field.area_distance(z.pos,b.field.post)
				if gap<closest and b.field.can_see(b.hero.pos,z.pos):
					closest=gap
					target=z
		if target:
			_launch(b,target)
	b.fire_cd=maxf(0,b.fire_cd)
	if k.weapon==5:
		if fire and b.hero.attack>0:
			b.heat+=dt
			b.cooling=0
		else:
			b.cooling+=dt
			if b.cooling>=0.5:
				b.heat=0
	_projectiles(b,dt)
	for event in b.pending_skill.duplicate():
		event.wait-=dt
		if event.wait<=0:
			_pulse(b,event)
			b.pending_skill.erase(event)
	if b.spirit>0 and b.spirit_cd<=0.00001:
		var z: Foe=b.nearest(b.hero.pos,1400,[],false)
		for foe: Foe in b.enemies:
			if foe.hp<=0 or foe.is_fake:
				continue
			if b.spirit_id==1 and (foe.is_elite or foe.is_leader) or b.spirit_id==2 and foe.kind=="orange" or b.spirit_id==3 and (foe.is_breaker or foe.kind=="runner"):
				z=foe
				break
		if z:
			b.fx("spirit",b.hero.pos+Vector2(-65,-25),z.pos,0.3,b.spirit_id)
			b.strike(z,30,true)
			b.spirit_cd=1
	if b.dodge>0 and (k.rank("冰径") or k.rank("火线")):
		if b.trails.is_empty() or b.trails[-1].at.distance_to(b.hero.pos)>32:
			b.trails.append({"at":b.hero.pos,"left":2.0*k.skill_factor("冰径"),"id":roundi((b.time+b.dodge)*10)})
	for zone in b.trails.duplicate():
		zone.left-=dt
		if zone.left<=0:
			b.trails.erase(zone)
			continue
		for z: Foe in b.enemies:
			if z.hp<=0 or Field.area_distance(z.pos,zone.at)>70:
				continue
			if k.rank("冰径"):
				z.chill=0.25
				if z.is_leader and z.trail_id!=zone.id:
					z.trail_id=zone.id
					_frost(b,z,1)
			elif z.burn_tick<=b.time:
				z.burn_tick=b.time+1
				b.strike(z,base(b)*0.25*k.skill_factor("火线"))
				_ignite(b,z)


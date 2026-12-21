extends RefCounted

const Actor := preload("res://game/actor.gd")
const Growth := preload("res://game/growth.gd")

# 冰川以释放点为中心。月影风暴的每一轮从角色当前位置重新找目标。
const ICE_WIDTH := 118.0
const ICE_CIRCLE := 246.0
const FLOWER_SIZE := 138.0
const WIND_WIDTH := 66.0
const VOLLEY_GAP := 1.1
const MOON_SPEED := 840.0
var origin := Vector2.ZERO
var direction := Vector2.RIGHT
var points: Array[Vector2] = []
var rays: Array[Vector2] = []
var victims: Array[Actor] = []
var strikes := []
var hazards := []
var ribbons := []
var next_event := 0
var elapsed := 0.0

func reset() -> void:
	points.clear()
	rays.clear()
	victims.clear()
	strikes.clear()
	hazards.clear()
	ribbons.clear()
	next_event=0
	elapsed=0

func arc(a: Vector2,b: Vector2,kind: String,life: float) -> void:
	ribbons.append({"a":a,"b":b,"kind":kind,"life":life,"duration":life})

func _chain(f, start: Vector2, ignore: Array, count: int, damage: int) -> void:
	var p := start
	for i in count:
		var z: Actor = f._target(p,258,ignore)
		if not z:
			break
		ignore.append(z)
		arc(p,z.pos,"bolt",0.31)
		f.hit(z,damage)
		p=z.pos

func _blast(f, center: Vector2, radius: float, damage: int, skip: Actor = null, is_burning := false, is_skill := false) -> void:
	f.effect("blossom",center,Color("ff7028"),radius,0.48)
	for enemy: Actor in f.enemies:
		if enemy==skip or enemy.hp<=0 or not enemy.is_awake:
			continue
		if center.distance_to(enemy.pos)<=radius and f.map.can_see(center,enemy.pos):
			f.hit(enemy,damage,is_skill)
			if is_burning:
				enemy.burn=2.1

func _push(f, z: Actor, delta: Vector2) -> void:
	if z.kind!="boss" and z.charge<=0 and z.windup<=0:
		z.pos=f.map.slide(z.pos,delta)

func on_hit(f, z: Actor, shot: Dictionary) -> void:
	var g: Growth = f.run.growth
	var damage: int = shot.power
	var impact := z.pos
	match f.run.hero_id:
		0:
			var is_returning: bool = shot.returning and z.mark>0
			if is_returning:
				damage+=12+g.rank("brand")*16
				z.mark=0
			elif not shot.returning:
				z.mark=2.5
			f.hit(z,damage)
			if shot.returning or g.rank("arc"):
				arc(impact-Vector2(0,90),impact,"bolt",0.24)
				_chain(f,impact,[z],2+2*g.rank("chain"),16)
		1:
			var is_ice: bool = z.chill>0 or g.rank("snow")>0
			if z.freeze>0:
				damage+=20*g.rank("shard")
			f.hit(z,damage)
			if is_ice and z.hp>0 and z.freeze<=0:
				f._stun(z,1.05+g.rank("frost")*0.25)
				z.chill=0
				f.effect("ice",impact,Color("b3efff"),60,0.45)
			else:
				z.chill=2.2
				f.effect("snow",impact,Color("aceaff"),46,0.37)
		2:
			f.hit(z,damage)
			if g.rank("ember"):
				z.burn=1.1+g.rank("ember")*0.5
			_blast(f,impact,88.0*(1+0.4*g.rank("blast")),roundi(damage*0.62),z,g.rank("wildfire")>0)
		3:
			f.hit(z,damage+g.rank("gust")*8)
			var dir: Vector2 = shot.velocity.normalized()
			arc(impact-dir*38,impact+dir*45,"gust",0.32)
			_push(f,z,dir*14)

func dodge(f, start: Vector2, end: Vector2) -> void:
	var g: Growth = f.run.growth
	match f.run.hero_id:
		0:
			arc(start,end,"bolt",0.4)
			_chain(f,start,[],1+3*g.rank("spark"),24)
		1,2:
			var is_ice: bool = f.run.hero_id==1
			var is_plus := g.rank("frost_step" if is_ice else "fire_step")>0
			for j in 4:
				hazards.append({"pos":start.lerp(end,j*0.25),"time":-j*0.075,"life":1.9 if is_ice else 1.3,
					"kind":"frost" if is_ice else "fire","plus":is_plus,"hits":[],"burst":false})
		3:
			arc(start,end,"gust",0.45)
			for z: Actor in f.enemies:
				if not z.is_awake or z.hp<=0:
					continue
				var near := Geometry2D.get_closest_point_to_segment(z.pos,start,end)
				if near.distance_to(z.pos)<95 and f.map.can_see(near,z.pos):
					_push(f,z,start.direction_to(z.pos)*102)
					f.hit(z,12)
			if g.rank("twister"):
				hazards.append({"pos":start,"time":0.0,"life":2.0,"kind":"wind","plus":true,"hits":[],"burst":false})

func _hazards(f, dt: float) -> void:
	for j in range(hazards.size()-1,-1,-1):
		var field: Dictionary = hazards[j]
		var was: float = field.time
		field.time+=dt
		if field.time>=field.life:
			hazards.remove_at(j)
			continue
		if field.time<0:
			continue
		var p: Vector2 = field.pos
		if field.kind=="fire" and field.plus and not field.burst and field.time>0.42:
			field.burst=true
			_blast(f,p,72,12)
		if field.kind=="wind" and int(field.time*3)>int(was*3):
			field.hits.clear()
		for z: Actor in f.enemies:
			if not z.is_awake or z.hp<=0 or field.hits.has(z):
				continue
			if z.pos.distance_to(p)>(84 if field.kind=="wind" else 48) or not f.map.can_see(p,z.pos):
				continue
			field.hits.append(z)
			match field.kind:
				"frost":
					z.chill=2
					if field.plus and z.freeze<=0:
						f._stun(z,0.9)
				"fire": z.burn=1.6
				"wind": f.hit(z,7)

func aim(f) -> void:
	var radius: float = f.run.hero().radius
	origin=f.hero.pos
	var first: Actor=f._target(origin,radius,[])
	direction=origin.direction_to(first.pos) if first else f.hero.face.normalized()
	if direction.is_zero_approx():
		direction=Vector2.DOWN
	points.clear()
	rays.clear()
	victims.clear()
	match f.run.hero_id:
		0,2:
			var is_lightning: bool = f.run.hero_id==0
			var p := origin
			for j in (6 if is_lightning else 5):
				var jump := 300.0 if is_lightning and j>0 else radius
				var z: Actor = f._target(p,jump,victims,radius)
				if not z:
					break
				points.append(z.pos)
				victims.append(z)
				if is_lightning:
					p=z.pos
			if points.is_empty():
				points.append(f.map.ray_end(origin,direction*radius*0.55))
			if not is_lightning:
				var count := points.size()
				while points.size()<5:
					var a := direction.rotated((points.size()-count)*TAU/4)
					points.append(f.map.ray_end(points[0],a*92))
		1:
			var end: Vector2 = f.map.ray_end(origin,direction*radius)
			var reach := end.distance_to(origin)
			for j in 6:
				var center := origin+direction*minf(reach,44+j*92)
				points.append(center)
				if center.distance_to(end)<2:
					break
		3:
			_aim_moons(f,origin)

func ice_width(growth: Growth, is_second: bool, distance: float) -> float:
	return ICE_WIDTH+maxf(0,distance-190)*0.28+(70 if is_second and growth.rank("avalanche") else 0)

func _aim_moons(f, start: Vector2) -> void:
	rays.clear()
	victims.clear()
	var radius: float=f.run.hero().radius
	for j in (5 if f.run.growth.rank("fan") else 3):
		var target: Actor=f._target(start,radius,victims)
		var dir := direction.rotated([0.0,-0.42,0.42,-0.84,0.84][j])
		if target:
			victims.append(target)
			if target.pos!=start:
				dir=start.direction_to(target.pos)
		rays.append(f.map.ray_end(start,dir*radius))

func _launch_moons(f) -> void:
	var start: Vector2=f.hero.pos
	if next_event>0:
		_aim_moons(f,start)
		f.sound("moonblade-fire-0")
	# 同一轮风刃经过同一只追兵只伤一次，回程卡另算一次。
	var hits := []
	var returns := []
	for j in rays.size():
		var dir := start.direction_to(rays[j])
		if dir.is_zero_approx():
			continue
		strikes.append({"pos":start,"dir":dir,"target":victims[j] if j<victims.size() else null,
			"left":start.distance_to(rays[j]),"turns":PackedVector2Array(),"back":false,"hits":hits,"returns":returns})
	next_event+=1

func _fly_moon(f, wave: Dictionary, dt: float) -> bool:
	var p: Vector2=wave.pos
	var target: Actor=wave.target
	var is_returning: bool=f.run.growth.rank("return")>0
	var step := MOON_SPEED*dt
	var next := p
	if wave.back:
		# 原路折返，不能穿过转角抄近道。
		while step>0 and not wave.turns.is_empty():
			var corner: Vector2=wave.turns[-1]
			var d := next.distance_to(corner)
			next=next.move_toward(corner,step)
			if d<=step:
				wave.turns.resize(wave.turns.size()-1)
			step-=d
		if next==p:
			return false
		wave.dir=p.direction_to(next)
	else:
		if target and target.hp>0 and target.is_awake and target not in wave.hits and target.pos!=p and f.map.can_see(p,target.pos):
			wave.dir=p.direction_to(target.pos)
		step=minf(step,wave.left)
		next=f.map.ray_end(p,wave.dir*step)
		wave.left-=step
		if is_returning:
			wave.turns.append(p)
		if next.distance_to(p)<step-0.01:
			wave.left=0.0
	wave.pos=next
	var touched: Array=wave.returns if wave.back else wave.hits
	for z: Actor in f.enemies:
		if not z.is_awake or z.hp<=0 or z in touched:
			continue
		var nearest := Geometry2D.get_closest_point_to_segment(z.pos,p,next)
		if z.pos.distance_to(nearest)>WIND_WIDTH or not f.map.can_see(nearest,z.pos):
			continue
		touched.append(z)
		f.hit(z,(20 if wave.back else 32)+f.run.growth.rank("gust")*8,true)
		_push(f,z,wave.dir*42)
	if wave.back:
		return not wave.turns.is_empty()
	if wave.left<=0:
		wave.back=is_returning
		return is_returning
	return true

func release(f) -> void:
	aim(f)
	elapsed=0
	next_event=0
	strikes.clear()
	match f.run.hero_id:
		0,1,2:
			var spacing: float = [0.14,0.115,0.21][f.run.hero_id]
			for j in points.size():
				strikes.append({"at":spacing*j,"id":j,"repeat":false})
			if f.run.hero_id==1 or f.run.growth.rank("storm") or f.run.growth.rank("bloom"):
				for j in points.size():
					strikes.append({"at":0.94+j*0.13,"id":j,"repeat":true})
				# 只有末击晚于技能结束（如回响雷鸣的第五、六道雷）才需要延长。
				if strikes[-1].at>f.skill_time:
					f.skill_time=strikes[-1].at+0.05
		3:
			if f.run.growth.rank("return"):
				f.skill_time=3.6
	_cast_tick(f,0)

func _strike(f, event: Dictionary) -> void:
	var j: int=event.id
	var p := points[j]
	var is_second: bool=event.repeat
	match f.run.hero_id:
		0:
			var from := points[j-1] if j else origin
			if j<victims.size():
				var target := victims[j]
				if target.is_awake and target.hp>0 and origin.distance_to(target.pos)<=f.run.hero().radius and f.map.can_see(from,target.pos):
					p=target.pos
					points[j]=p
					f.hit(target,53 if is_second else 98,true)
			arc(from,p,"boomerang",0.26)
			arc(p+Vector2(20,-238),p,"bolt",0.32)
			if j==points.size()-1:
				arc(p,origin,"boomerang",0.36)
		1:
			var width := ice_width(f.run.growth,is_second,origin.distance_to(p))
			if j==0:
				f.effect("ring",origin,Color("85eaff"),ICE_CIRCLE,0.53)
			f.effect("snow" if is_second else "ice",p,Color("aff5ff"),width,0.55 if is_second else 1.04)
			for z: Actor in f.enemies:
				if z in victims or not z.is_awake or z.hp<=0:
					continue
				var is_in_ring: bool= j==0 and z.pos.distance_to(origin)<=ICE_CIRCLE and f.map.can_see(origin,z.pos)
				var is_in_row: bool= absf((z.pos-p).dot(direction))<=55 and absf((z.pos-p).dot(direction.orthogonal()))<=width and f.map.can_see(p,z.pos)
				if is_in_ring or is_in_row:
					victims.append(z)
					if not is_second:
						f._stun(z,2)
					f.hit(z,48 if is_second else 64,true)
			if j==points.size()-1:
				victims.clear()
		2:
			if j<victims.size() and victims[j].hp>0 and victims[j].is_awake and origin.distance_to(victims[j].pos)<=f.run.hero().radius and f.map.can_see(origin,victims[j].pos):
				p=victims[j].pos
				points[j]=p
			_blast(f,p,FLOWER_SIZE,26 if is_second else 56,null,false,true)
	f.sound(f.run.hero().sound+"-fire-0")

func _cast_tick(f, dt: float) -> void:
	elapsed+=dt
	if f.run.hero_id!=3:
		while next_event<strikes.size() and strikes[next_event].at<=elapsed:
			_strike(f,strikes[next_event])
			next_event+=1
		return
	if next_event<3 and elapsed>=next_event*VOLLEY_GAP:
		_launch_moons(f)
	if dt>0:
		for i in range(strikes.size()-1,-1,-1):
			if not _fly_moon(f,strikes[i],dt):
				strikes.remove_at(i)

func update(f,dt: float) -> void:
	for i in range(ribbons.size()-1,-1,-1):
		ribbons[i].life-=dt
		if ribbons[i].life<=0:
			ribbons.remove_at(i)
	_hazards(f,dt)
	if f.is_aiming:
		aim(f)
	if f.skill_time>0:
		_cast_tick(f,dt)
		f.skill_time=maxf(0,f.skill_time-dt)

func burst(f, p: Vector2, radius: float, is_rescue: bool) -> void:
	f.effect("ring",p,Color(f.run.hero().color),radius,0.42)
	for z: Actor in f.enemies:
		if not z.is_awake or z.hp<=0 or z.pos.distance_to(p)>radius or not f.map.can_see(p,z.pos):
			continue
		match f.run.hero_id:
			0: arc(p,z.pos,"bolt",0.3)
			1: f._stun(z,0.85)
			2: z.burn=2.0
			3: arc(p,z.pos,"gust",0.28)
		if is_rescue or f.run.hero_id==3:
			_push(f,z,p.direction_to(z.pos)*90)
		f.hit(z,15 if is_rescue else 27,true)

func pulse(f) -> void:
	var p: Vector2=f.hero.pos
	match f.run.hero_id:
		0: _chain(f,p,[],6,42)
		1: burst(f,p,250,false)
		2:
			_blast(f,p,191,36,null,true,true)
			for j in 8:
				hazards.append({"pos":p+Vector2.RIGHT.rotated(j*PI/4)*96,"time":0.0,"life":2.9,"kind":"fire","plus":true,"hits":[],"burst":false})
		3:
			burst(f,p,212,false)
			hazards.append({"pos":p,"time":0.0,"life":2.0,"kind":"wind","plus":true,"hits":[],"burst":false})

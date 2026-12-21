extends RefCounted

const Combat := preload("res://game/combat.gd")
const Element := preload("res://game/element.gd")
const Art := preload("res://ui/art.gd")
const ROLL := preload("res://art/actors/dodge.webp")
const SPELLS := preload("res://art/actors/spells.webp")
const CRYSTALS := Rect2(61,20,521,565)
const PETALS := Rect2(630,8,605,588)
const MOON := Rect2(104,609,462,600)
const FLASH := Rect2(643,612,588,600)
const ICE := Color("9aeeff")
const BOLT := Color("b18dff")
const WIND := Color("3bebb4")
const LIGHT := Color("fff9cb")

static func dodge(node: Node2D, f: Combat, p: Vector2, art: Art) -> void:
	var step := 1.0-f.dodge_left/Combat.DODGE_TIME
	var id := f.run.hero_id
	var size := f.hero.height*1.12
	var progress := sin(PI*step)
	var lift: float = [3.0,8.0,37.0,30.0][id]*progress
	var frame := clampi(int(step*4),0,3)
	var lower := 0.0
	if id==0:
		lower=7*progress
	var box := Rect2([0,310,620,942][frame],[0,310,618,945][id],[306,310,320,311][frame],[308,304,321,308][id])
	var sheet: Texture2D=ROLL
	var dest := Rect2(-size*0.5,-size*0.92,size,size)
	if id in [0,2]:
		sheet=art.pages.dodge_family
		box=art.regions.dodge_family[frame+(0 if id==0 else 4)]
		var pixels := 400.0 if id==0 else 360.0
		var span := box.size*(f.hero.height*0.97/pixels)
		dest=Rect2(Vector2(-span.x*0.55,-span.y),span)
	var foot := p+Vector2(0,lower-lift)
	var flip := -1 if f.dodge_direction.x<0 else 1
	for j in [2,1,0]:
		var trail: Vector2= f.dodge_direction*(0.013*j*f.dodge_start.distance_to(f.dodge_end)*5*progress)
		node.draw_set_transform(foot-trail,0,Vector2(flip,1))
		var tint := Color.WHITE if j==0 else Color(Color(f.run.hero().color),0.21*progress)
		node.draw_texture_rect_region(sheet,dest,box,tint)
	node.draw_set_transform(Vector2.ZERO)

static func _lane(node: Node2D, a: Vector2, b: Vector2, width: float, tint: Color) -> void:
	if a.distance_to(b)<1:
		return
	var n := a.direction_to(b).orthogonal()*width
	node.draw_colored_polygon(PackedVector2Array([a+n,b+n,b-n,a-n]),Color(tint,0.18))
	for s in [-1,1]:
		node.draw_line(a+n*s,b+n*s,Color(tint,0.95),3,true)
	node.draw_line(b-n,b+n,LIGHT,3,true)

static func preview(node: Node2D,f: Combat,camera: Vector2) -> void:
	var m := f.magic
	if f.is_aiming:
		var p := m.origin-camera
		match f.run.hero_id:
			0:
				for point in m.points:
					var q := point-camera
					node.draw_line(p,q,Color("513575"),8,true)
					node.draw_line(p,q,Color("ffeab3"),3,true)
					node.draw_arc(q,36,0,TAU,36,BOLT,5,true)
					p=q
			1:
				if not m.points.is_empty():
					node.draw_circle(p,Element.ICE_CIRCLE,Color(ICE,0.15))
					node.draw_arc(p,Element.ICE_CIRCLE,0,TAU,72,ICE,3,true)
					for q in m.points:
						var d := q.distance_to(m.origin)
						var a := q-camera-m.direction*55
						var b := q-camera+m.direction*55
						if f.run.growth.rank("avalanche"):
							_lane(node,a,b,m.ice_width(f.run.growth,true,d),Color("75b2ff"))
						_lane(node,a,b,m.ice_width(f.run.growth,false,d),ICE)
			2:
				for q in m.points:
					node.draw_circle(q-camera,Element.FLOWER_SIZE,Color(1,0.36,0.02,0.12))
					node.draw_arc(q-camera,Element.FLOWER_SIZE,0,TAU,56,Color("ffb946"),3,true)
					_flower(node,q-camera,20,0.4)
			3:
				node.draw_arc(p,f.run.hero().radius,0,TAU,96,Color(WIND,0.8),3,true)
				for q in m.rays:
					_lane(node,p,q-camera,Element.WIND_WIDTH,WIND)
				for enemy in m.victims:
					node.draw_arc(enemy.pos-camera,38,0,TAU,32,LIGHT,3,true)
	for field in m.hazards:
		if field.time<0:
			continue
		var pos: Vector2=field.pos-camera
		var fade := minf(1,field.life*3-field.time*3)
		match field.kind:
			"frost":
				node.draw_circle(pos,43,Color(0.47,0.84,1,0.36*fade))
				for j in 3:
					var axis := Vector2.RIGHT.rotated(PI/3*j)*29
					node.draw_line(pos-axis,pos+axis,Color(ICE,fade),4,true)
					for k in [-1,1]:
						var from: Vector2=pos+k*axis*0.55
						for side in [-1,1]:
							node.draw_line(from,from+(axis*k+axis.orthogonal()*side)*0.27,Color(Color.WHITE,fade),2,true)
			"fire":
				_flower(node,pos,30*fade,field.time)
			"wind":
				for j in 5:
					var a: float=field.time*14+j
					node.draw_arc(pos-Vector2(0,14*j),24+j*10,a,a+PI*1.5,24,Color(WIND,fade),6,true)

static func _flower(node: Node2D,pos: Vector2,size: float,phase: float) -> void:
	if size<0.2:
		return
	node.draw_set_transform(pos,phase)
	node.draw_texture_rect_region(SPELLS,Rect2(-size,-size,size*2,size*2),PETALS,Color(1,1,1,0.92))
	node.draw_set_transform(Vector2.ZERO)

static func particles(node: Node2D,fx: Dictionary,p: Vector2,fraction: float) -> void:
	var size: float=fx.size
	match fx.kind:
		"blossom":
			_flower(node,p-Vector2(0,25*fraction),size*sin(PI*sqrt(fraction)),fx.seed+fraction*0.6)
			for j in 13:
				var dir := Vector2.RIGHT.rotated(j*2.4)
				var q := p+dir*size*sqrt(fraction)-Vector2(0,sin(fraction*PI)*40)
				node.draw_line(q,q-dir*12,Color(1,0.84,0.21,1-fraction),5,true)
		"ice":
			var rise := minf(1,fraction*6)*minf(1,(1-fraction)*7)
			if rise<0.025:
				return
			var width := size*1.19
			var height := size*1.31*rise
			node.draw_texture_rect_region(SPELLS,Rect2(p.x-width*0.5,p.y-height+7,width,height),CRYSTALS,Color(1,1,1,0.88))
		"snow":
			for j in 16:
				var dir := Vector2.RIGHT.rotated(j*2.4+fx.seed)
				var q := p+dir*size*sqrt(fraction)-Vector2(0,54+36*sin(PI*fraction))
				node.draw_line(q,q+dir*18,Color(ICE,1-fraction),6,true)
				node.draw_line(q,q+dir*15,Color(Color.WHITE,1-fraction),2,true)

static func _crescent(node: Node2D, p: Vector2, dir: Vector2, s: float, alpha: float) -> void:
	node.draw_set_transform(p,dir.angle())
	# 弯刀前缘贴着命中点，叶片和尾迹在后面。
	node.draw_texture_rect_region(SPELLS,Rect2(-s*1.18,-s,s*1.54,s*2),MOON,Color(Color.WHITE,alpha))
	node.draw_set_transform(Vector2.ZERO)

static func moon(node: Node2D, art: Art, p: Vector2, dir: Vector2, size: float, alpha := 1.0) -> void:
	# 原来的金色弯刀始终位于青绿色风刃前缘，转向时刀背跟着飞行方向走。
	_crescent(node,p-dir*size*0.3,dir,size*0.76,alpha)
	art.item(node,3,p,size,dir.angle()+0.45,Color(Color.WHITE,alpha))

static func _bolt(node: Node2D, a: Vector2, b: Vector2, alpha: float, t: float) -> void:
	if a.distance_squared_to(b)<1:
		return
	var spine := PackedVector2Array([a])
	var n := a.direction_to(b).orthogonal()
	for j in range(1,9):
		var q := a.lerp(b,j/9.0)+n*sin(j*43.3+floor(t*21))*15
		spine.append(q)
		if j%3==0:
			node.draw_line(q,q+n*39+Vector2(4,-14),Color(BOLT,alpha),3,true)
	spine.append(b)
	node.draw_polyline(spine,Color(BOLT,alpha*0.42),17,true)
	node.draw_polyline(spine,Color(BOLT,alpha),8,true)
	node.draw_polyline(spine,Color(Color.WHITE,alpha),3,true)
	var radius := 30.0+24.0*alpha
	node.draw_texture_rect_region(SPELLS,Rect2(b-Vector2.ONE*radius,Vector2.ONE*radius*2),FLASH,Color(Color.WHITE,alpha))

static func paint(node: Node2D, f: Combat, camera: Vector2,art: Art) -> void:
	var m := f.magic
	if f.run.hero_id==3 and f.skill_time>0:
		for wave in m.strikes:
			var p: Vector2=wave.pos-camera-Vector2(0,38)
			moon(node,art,p,wave.dir,Element.WIND_WIDTH*1.38,minf(1,f.skill_time*6))
	for r in m.ribbons:
		var a: Vector2=r.a-camera-Vector2(0,36)
		var b: Vector2=r.b-camera-Vector2(0,36)
		var fade: float=r.life/r.duration
		match r.kind:
			"bolt": _bolt(node,a,b,fade,f.time)
			"boomerang":
				var p := a.lerp(b,1.0-fade)
				art.item(node,0,p,86,f.time*16)
				node.draw_line(a,p,Color(LIGHT,fade),5,true)
			"gust": _crescent(node,a.lerp(b,1.0-fade),a.direction_to(b),42,fade)

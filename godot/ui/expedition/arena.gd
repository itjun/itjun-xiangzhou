extends Node2D

const Art := preload("res://ui/art.gd")
const Actor := preload("res://game/actor.gd")
const Run := preload("res://game/expedition/valley_run.gd")
const Kit := Run.Kit
const Plan := Run.Plan
const C := Run.C
const Battle := Run.Battle
const Field := Battle.Field
const Foe := Battle.Foe
const Stories := Plan.Stories
const SCREEN := Rect2(0,0,1344,756)
const PAPER := Color("fff3d6")
const MINT := Color("b6e8c0")
const INK := Color("183934")
const GOLD := Color("ffd77c")
const EDGE := Color("e9d098")
const SHADE := Color("103634f3")
const ELEMENTS := [Color("c39aec"),Color("86e2ff"),Color("ff9251"),Color("66ddbe")]
const PROPS := preload("res://art/expedition/props.png")
const KEEPSAKES := preload("res://art/expedition/keepsakes.png")
const ITEMS := preload("res://art/expedition/weapons.png")
# 一张图分两块空场，所有影响碰撞和玩法的对象独立按脚底坐标绘制。
const PLATES := ["market","orchard","market","gate","clock","clock","gate","workshop","orchard","park","workshop","park"]
const LOWER := [2,4,6,8,10,11]
const OBJECTS := [
	Rect2(109,26,236,385),Rect2(480,103,300,269),Rect2(889,57,328,331),
	Rect2(28,546,365,145),Rect2(432,542,391,174),Rect2(870,500,349,245),
	Rect2(46,933,353,255),Rect2(463,924,326,264),Rect2(874,861,331,352)
]
var art: Art
var run: Run
var elapsed_ui := 0.0
var room_texture: Texture2D
var room_id := -1
var indoor_hero: Actor
var plates := {}

var show_hint := 0.0

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func text(line: String, x: float, y: float, size := 20, col := PAPER, centered := true, stroke := 0) -> void:
	art.label(self,line,Vector2(x,y),size,col,centered,stroke)

func box(rect: Rect2, fill := SHADE, radius := 13, edge := Color.TRANSPARENT, border := 1.5) -> void:
	art.panel(self,rect,fill,radius,edge,border)

func icon(i: int, pos: Vector2, size: float, angle := 0.0, tint := Color.WHITE) -> void:
	var cell := Vector2(ITEMS.get_size())/4
	var src := Rect2(Vector2(i%4,i/4)*cell+Vector2.ONE*2,cell-Vector2.ONE*4)
	draw_set_transform(pos,angle)
	draw_texture_rect_region(ITEMS,Rect2(Vector2.ONE*(-size*0.5),Vector2.ONE*size),src,tint)
	draw_set_transform(Vector2.ZERO)

func item(id: int, pos: Vector2, width: float, rotation_angle := 0.0) -> void:
	Art.objective(self,id,pos,width,rotation_angle)

func keepsake(id: int, pos: Vector2, width: float) -> void:
	var cell := Vector2(KEEPSAKES.get_size())/4.0
	var source := Rect2(Vector2(id%4,id/4)*cell+Vector2.ONE*2,cell-Vector2.ONE*4)
	draw_texture_rect_region(KEEPSAKES,Rect2(pos-Vector2.ONE*width*0.5,Vector2.ONE*width),source)

func prop(id: int, foot: Vector2, width: float, tint := Color.WHITE) -> void:
	var src: Rect2=OBJECTS[id]
	var height := width*src.size.y/src.size.x
	draw_texture_rect_region(PROPS,Rect2(foot-Vector2(width*0.5,height),Vector2(width,height)),src,tint)

func festival(id: int, foot: Vector2, height: float, tint := Color.WHITE) -> void:
	Art.festival(self,id,foot,height,tint)

func plate(zone: int, rect := SCREEN, tint := Color.WHITE) -> void:
	var file: String=PLATES[zone]
	var lower := zone in LOWER
	if zone==8:
		file="crossings"
		lower=run!=null and run.plan!=null and run.plan.bridge in [0,3]
	elif zone==0 and (run==null or run.story!=0) or zone==5 and run!=null:
		file="plazas"
		lower=zone==5
	if not plates.has(file):
		plates[file]=load("res://art/expedition/"+file+".png")
	var tex: Texture2D=plates[file]
	var half := tex.get_height()/2.0
	var crop := 96 if file=="crossings" else 0
	draw_texture_rect_region(tex,rect,Rect2(0,(half+3 if lower else 1)+crop,tex.get_width(),half-5-crop),tint)

func ellipse(pos: Vector2, radius: float, fill: Color, outline := Color.TRANSPARENT, width := 2.0) -> void:
	draw_set_transform(pos,0,Field.PLANE)
	if fill.a>0:
		draw_circle(Vector2.ZERO,radius,fill,true,-1,true)
	if outline.a>0:
		draw_arc(Vector2.ZERO,radius,0,TAU,68,outline,width,true)
	draw_set_transform(Vector2.ZERO)

func shadow(pos: Vector2, width: float) -> void:
	draw_set_transform(pos,0,Vector2(1,0.28))
	draw_circle(Vector2.ZERO,width,Color("37251547"),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func tag(label: String, pos: Vector2, color := SHADE, ink := PAPER, size := 17) -> void:
	var w := art.width(label,size)+26
	pos.x=clampf(pos.x,w*0.5+5,1339-w*0.5)
	box(Rect2(pos-Vector2(w/2,20),Vector2(w,size+11)),color,10)
	text(label,pos.x,pos.y+1,size,ink)

func bar(p: Vector2, span: Vector2, value: float, color: Color) -> void:
	box(Rect2(p,span),Color("231f1dd6"),4)
	var width := clampf(value,0,1)*(span.x-4)
	if width>1:
		box(Rect2(p+Vector2(2,2),Vector2(width,span.y-4)),color,3)

func _rope(b: Battle) -> void:
	var center := b.field.post
	var radius := Field.ROPE
	ellipse(center,radius,Color("fff2a525"),GOLD if b.away<=0 else Color("f36844"),4)
	if b.is_defending:
		draw_set_transform(center,0,Field.PLANE)
		draw_arc(Vector2.ZERO,radius-8,-PI/2,TAU*b.hold/b.plan.hold_time()-PI/2,100,Color("237253"),6,true)
		draw_set_transform(Vector2.ZERO)

func _fan(origin: Vector2, axis: Vector2, angle: float, reach: float) -> PackedVector2Array:
	var points := PackedVector2Array([origin])
	var start := (axis/Field.PLANE).angle()-angle
	for j in 23:
		points.append(origin+Vector2.from_angle(start+2*angle*j/22.0)*reach*Field.PLANE)
	return points

func _warning(z: Foe) -> void:
	if z.attack_kind=="call":
		tag("正在吹哨，快打断！",z.pos-Vector2(0,149),Color("882f1a"))
		return
	var points := PackedVector2Array()
	if z.attack_kind=="swipe":
		points=_fan(z.pos,z.face,z.angle,z.reach)
	elif z.attack_kind=="dash":
		var angle := ((z.aim-z.pos)/Field.PLANE).angle()
		for j in 17:
			points.append(z.aim+Vector2.from_angle(angle-PI/2+PI*j/16)*z.radius*Field.PLANE)
		for j in 17:
			points.append(z.pos+Vector2.from_angle(angle+PI/2+PI*j/16)*z.radius*Field.PLANE)
	else:
		for j in 40:
			points.append(z.aim+Vector2.from_angle(TAU*j/40)*z.radius*Field.PLANE)
	if z.attack_kind=="swipe":
		for i in range(1,points.size()):
			points[i]=run.battle.field.sight_end(z.pos,points[i])
	var locked := z.windup<=Battle.Enemy.lock_seconds(run.plan,z.attack_kind)
	var red := Color("9d2515") if locked else Color("b33b20")
	draw_colored_polygon(points,Color(red,0.34 if locked else 0.17))
	points.append(points[0])
	draw_polyline(points,red,3.0 if locked else 2.1,true)
	# 斜纹裁切到预警边界，色弱时也能辨认攻击范围。
	var low := INF
	var high := -INF
	for p in points:
		low=minf(low,p.x-p.y)
		high=maxf(high,p.x-p.y)
	for j in range(ceili(low),floori(high),15):
		var ends := PackedVector2Array()
		for i in points.size()-1:
			var a := points[i]
			var b := points[i+1]
			var da := a.x-a.y-j
			var db := b.x-b.y-j
			if (da<0)!=(db<0):
				ends.append(a.lerp(b,da/(da-db)))
		if ends.size()==2:
			draw_line(ends[0],ends[1],Color(red,0.74),1.6,true)
	if z.attack_kind=="throw":
		var t := clampf(1.0-z.windup/z.duration,0,1)
		icon(8,(z.pos-Vector2(0,58)).lerp(z.aim,t)-Vector2(0,sin(t*PI)*122),37,6*t,Color("ffca79"))

func helper(id: int, pos: Vector2, height: float) -> void:
	if id in [1,2]:
		Art.figure(self,id+3,pos-Vector2(0,8 if id==2 else 0),height)
	else:
		var person := Actor.new(C.HEROES[id].id,Vector2.ZERO,1,0,0,height)
		person.face=Vector2(1.0,0.7)
		art.person(self,person,pos,height,Color("bedfffde"))

func _person(b: Battle, a: Actor, player: bool) -> void:
	var pos := a.pos
	var size := a.height
	shadow(pos,size*0.29)
	var tint := Color.WHITE
	if a.hurt>0:
		tint=Color(1.35,0.66,0.56)
	if a.freeze>0:
		tint=Color("85d9fa")
	if player:
		if b.dodge>0:
			pos.y-=sin(b.dodge/Battle.DODGE_TIME*PI)*24
			tint.a=0.74
			art.person(self,a,pos-b.dash*40,size,Color(1,1,1,0.24))
		if b.kit.shield>0:
			ellipse(pos,37,Color.TRANSPARENT,Color("427688bc"),3)
		elif b.wind>0:
			ellipse(pos,57,Color.TRANSPARENT,Color("287553b1"),3)
		if b.spirit>0:
			helper(b.spirit_id,pos+Vector2(-65,-19+sin(4*b.time)*3),size*0.76)
		if a.attack>0:
			var side := 1 if a.face.x>=0 else -1
			var id := b.kit.weapon
			if id in [1,3,5,7]:
				art.person(self,a,pos,size,tint)
				icon(id,pos+Vector2(side*size*0.39,-size*0.48),size*0.55,-0.8+a.attack*4)
				return
	elif a.is_leader and b.plan.story==3 and a.reveal<2 or a is Foe and a.is_fake:
		var radians := (1 if a.is_fake else -1)*b.time*2.6
		var p := pos+Vector2.from_angle(radians)*Vector2(89,49)
		ellipse(pos,89,Color.TRANSPARENT,Color("704c28"),3)
		festival(10 if a.is_fake else 9,p,58 if a.is_fake else 77)
	if a.is_leader and b.plan.story==0:
		Art.figure(self,7,pos,size,tint)
	else:
		art.person(self,a,pos,size,tint,a is Foe and a.is_guarded)
	if player:
		return
	if a.is_leader and b.plan.story==3 and b.plan.is_family:
		text("红灯倒着转" if a.reveal<2 else "真身",pos.x,pos.y-size-17,22,PAPER,true,5)
	if not a.is_leader and not a.is_fake and (a.hp<a.maximum or a.is_elite or a.is_breaker):
		var y := pos.y-size-11
		bar(Vector2(pos.x-32,y),Vector2(64,9),float(a.hp)/a.maximum,Color("e3643c") if not a.is_breaker else GOLD)
	if a.is_breaker and b.is_defending:
		text("拆塔",pos.x,pos.y-size-14,15,GOLD,true,4)
	if a.freeze>0:
		icon(2,pos-Vector2(0,size*0.47),size*0.74,0,Color(1,1,1,0.7))
	elif a.mark>0 or a.burn>0 or a.chill>0:
		icon(4 if a.burn>0 else (2 if a.chill>0 else 0),pos-Vector2(23,size*0.85),26)
	if (a.expose>0 or a is Foe and a.break_time>0) and not (a.is_leader and b.plan.story==3 and b.plan.is_family):
		text("破绽",pos.x,pos.y-size-19,17,GOLD,true,4)

func _machine(b: Battle) -> void:
	var p := b.machine
	var kind := b.plan.mechanism()
	shadow(p,46)
	match kind:
		"金钟","护灯铃":
			if b.bell_target()!=null:
				ellipse(p,88,Color("ffe3a03b"),GOLD,4)
			prop(8,p,103 if b.bell_target()!=null else 83)
		"空筐": prop(7,p,76)
		"桥栏": prop(4,p,112)
		"草捆":
			if b.charge_cd<5.52:
				prop(5,p,101)
		"水闸": item(8,p-Vector2(0,43),91)
		"彩灯": item(11,p-Vector2(0,41),84)
		"电箱":
			if not b.field.is_town_box:
				item(7 if b.is_switched else 6,p-Vector2(0,36),91)
	if not b.is_cleared:
		text(kind if b.charge_cd<=0 else "%.1f"%b.charge_cd,p.x,p.y+22,17,GOLD,true,4)

func _goal(b: Battle) -> void:
	var pos := b.field.goal
	if b.plan.has_power_box():
		if not b.field.is_town_box and b.field.lever!=pos:
			shadow(pos,38)
			item(6,pos-Vector2(0,36),90)
	elif b.field.lever==Vector2.ZERO:
		if run.story==1 and b.objective_done():
			return
		var center := pos-Vector2(0,32)
		shadow(pos,39)
		match run.story:
			0:
				if run.stage==3:
					prop(6,pos,116)
				else:
					prop(7,pos,98)
					for i in b.field.apples.size():
						if (b.gathered & (1<<i))!=0 or b.is_cleared:
							icon(8,pos+Vector2(-23+i*21,-27-8*(i%2)),32,i*0.5-0.4)
			1: item(run.stage,center,72)
			2: item(4,center,82)
			3: item(5,center,94)
			4: icon(14,center,72)
	if b.is_cleared and not b.objective_done():
		tag(run.plan.objective(),pos-Vector2(0,151 if b.field.is_town_box else 109),SHADE,GOLD,21)

func _effect(e: Dictionary) -> void:
	var start: Vector2=e.a
	var end: Vector2=e.b
	var t: float=1.0-e.left/e.duration
	var color: Color=ELEMENTS[run.kit.hero_id]
	var radius: float=maxf(e.value,64)
	match e.kind:
		"arc":
			var v := PackedVector2Array()
			for i in 7:
				v.append(start.lerp(end,i/6.0)-Vector2(0,42+sin(i*4.7+t*5)*12))
			draw_polyline(v,Color("78519f"),4,true)
			draw_polyline(v,Color(PAPER,1-t),2,true)
		"spirit": icon(int(e.value)*2,start.lerp(end,t)-Vector2(0,39+sin(t*PI)*28),40,t*4)
		"shard": icon(2,start.lerp(end,t)-Vector2(0,35),42,t*5)
		"fire": icon(4,start.lerp(end,t)-Vector2(0,32+t*19),radius*(1-t*0.52),0.5,Color(1,1,1,1-t))
		"spray","hammer":
			var cone := _fan(start,end-start,e.value,Field.area_distance(start,end))
			draw_colored_polygon(cone,Color(color,0.27))
			for i in 5:
				var pt := cone[2+i*5]
				icon(4 if e.kind=="spray" else 2,start.lerp(pt,0.24+t*0.76)-Vector2(0,26),46,t*5,Color(1,1,1,1-t))
		"hit":
			if e.value>=12:
				text(str(int(e.value)),start.x+18,start.y-64-43*t,17,Color(PAPER,1-t*t),true,3)
		"fall":
			for i in 5:
				var p := start+Vector2.from_angle(i*1.256)*46*t*Field.PLANE
				draw_circle(p,8*(1-t),Color("c19c65"))
		"burst":
			ellipse(start,radius*(0.8+0.2*t),Color("99341d22"),Color(Color("ba5134"),1-t),3)
		"apple": icon(8,start.lerp(end,t)-Vector2(0,22+sin(PI*t)*83),40,t*PI)
		"crate": prop(7,start.lerp(end,t),78)
		"hay":
			var p := start.lerp(end,t)
			shadow(p,54)
			prop(5,p-Vector2(0,absf(sin(3*PI*t))*13),101)
		"water":
			var sign_x := signf(end.x-start.x)
			for i in 8:
				var p := start.lerp(end,t)+Vector2((i%3-1)*51,(i-3.5)*34)
				var tail := Vector2(-sign_x*107,-58)
				draw_line(p+tail,p,Color(0.31,0.62,0.70,0.54*(1-t)),15,true)
				draw_line(p+tail*0.62,p,Color(0.95,0.99,0.99,0.84*(1-t)),4,true)
		"switch":
			ellipse(start,112*t,Color.TRANSPARENT,Color(0.94,0.79,0.43,1-t),4)
		_:
			ellipse(start,radius*t,Color(color,0.14*(1-t)),Color(color,1-t),5)
			for i in 8:
				var pt := start+Vector2.from_angle(i*PI/4+t*0.4)*radius*t*Field.PLANE
				icon(run.kit.hero_id*2,pt,43,t*5,Color(1,1,1,1-t))

func red_box(foot: Vector2, is_open: bool, is_locked := false, growth := false) -> void:
	if growth:
		ellipse(foot,63,Color("ffd56566"),GOLD,4)
	shadow(foot,52)
	prop(2 if is_open else 1,foot,101 if is_open else 98,Color("bcb2a6") if is_locked or is_open else Color.WHITE)
	if is_open:
		return
	var label := "守塔后开" if is_locked else ("成长箱" if growth else "补给箱")
	var p := foot-Vector2(0,102+sin(elapsed_ui*3)*3)
	var width := 106.0 if is_locked else 88.0
	box(Rect2(p-Vector2(width*0.5,18),Vector2(width,33)),INK if is_locked else Color("832f23"),10,PAPER,2)
	text(label,p.x,p.y+6,20,PAPER)

func draw_field() -> void:
	var b := run.battle
	var f := b.field
	if b.plan.is_boss and b.plan.town and b.hero.pos.distance_to(f.center)>730:
		ellipse(f.center,1050,Color.TRANSPARENT,Color("ffe89c80"),4)
	if not b.is_cleared:
		for i in f.apples.size():
			if (b.gathered & (1<<i))==0:
				var fruit := f.apples[i]
				shadow(fruit,21)
				icon(8,fruit-Vector2(0,19+2*sin(i+elapsed_ui*3)),47,0.4*i-0.35)
	if f.post!=Vector2.ZERO:
		_rope(b)
	if f.gates.has("water"):
		var gate_pos := f.gate.get_center()+Vector2(0,14)
		shadow(gate_pos,62)
		prop(4,gate_pos,f.gate.size.x)
		item(8,gate_pos-Vector2(0,27),54)
	for trace in b.trails:
		ellipse(trace.at,37,Color(ELEMENTS[b.kit.hero_id],0.5*minf(trace.left,1.0)))
	if b.signal_time>0:
		icon(12,b.lure-Vector2(0,32),45,0.2*sin(elapsed_ui*9))
	if b.is_aiming:
		ellipse(b.hero.pos,Battle.Weapons.spell_radius(b.kit.hero_id),Color("2f755735"),Color("215951"),3)
	for z: Foe in b.enemies:
		if z.windup>0 or z.charge>0:
			_warning(z)
	var rows: Array=[]
	for cover in f.covers:
		rows.append([cover.at.y,"cover",cover])
	for z: Foe in b.enemies:
		rows.append([z.pos.y,"foe",z])
	rows.append([b.hero.pos.y,"hero",b.hero])
	if f.chest!=Vector2.ZERO and not b.is_failed:
		rows.append([f.chest.y,"chest",null])
	if f.post!=Vector2.ZERO:
		# 手动走到塔后或与塔脚重叠时，先画半透明塔身，再画完整人物。
		var delta := b.hero.pos-f.post
		var is_behind := absf(delta.x)<99 and delta.y<=0 and delta.y> -193
		rows.append([b.hero.pos.y-1 if is_behind else f.post.y,"post",is_behind])
	if b.machine!=Vector2.ZERO:
		rows.append([b.machine.y,"machine",null])
	if f.goal!=Vector2.ZERO and (b.is_cleared or run.plan.has_power_box() or run.story in [0,1]):
		rows.append([f.goal.y,"task",null])
	if run.plan.is_boss and run.story==0:
		rows.append([f.fruit.y,"fruit",null])
	if b.cart!=Vector2.ZERO:
		rows.append([b.cart.y,"cart",null])
	rows.sort_custom(func(a,c):return a[0]<c[0])
	for row in rows:
		match row[1]:
			"hero","foe": _person(b,row[2],row[1]=="hero")
			"cover":
				var cover: Dictionary=row[2]
				shadow(cover.at-Vector2(0,5),cover.width*0.48)
				var faded: bool=absf(b.hero.pos.x-cover.at.x)<cover.width/2+28 and b.hero.pos.y<cover.at.y and b.hero.pos.y>cover.at.y-103
				prop(cover.id,cover.at+Vector2(0,4),cover.width,Color(1,1,1,0.48 if faded else 1.0))
			"chest": red_box(f.chest,b.is_box_open,run.plan.is_tower and not b.is_defended)
			"machine": _machine(b)
			"task": _goal(b)
			"fruit": prop(6,f.fruit,134)
			"cart":
				if run.story==0:
					prop(6,b.cart,130)
				else:
					Art.figure(self,6,b.cart,104)
					Art.figure(self,0,b.cart+Vector2(-61,8),87)
			"post":
				shadow(f.post,45)
				prop(0,f.post,109,Color(1,1,1,0.45 if row[2] or b.is_failed else 1.0))
				bar(f.post-Vector2(44,193),Vector2(88,11),b.tower_hp/100.0,GOLD)
	for shot in b.shots:
		var i: int=shot.kind
		var p: Vector2=shot.p-Vector2(0,39)
		if i==1:
			var tip: Vector2=p+shot.v.normalized()*14
			draw_line(p-shot.v.normalized()*35,tip,Color("6d3920"),5,true)
			draw_line(p-shot.v.normalized()*35,tip,GOLD,2,true)
			draw_circle(tip,5,GOLD)
		else:
			icon(i if i!=7 else 6,p,48,shot.age*13)
	for e in b.effects:
		_effect(e)

func draw_inside(dt: float) -> void:
	if room_texture==null or room_id!=run.room_id:
		room_id=run.room_id
		room_texture=load("res://art/rooms/room%d.webp"%room_id)
		var stats: Dictionary=C.HEROES[run.kit.hero_id]
		indoor_hero=Actor.new(stats.id,run.position_inside,1,0,0,124)
		indoor_hero.face=Vector2.UP
	indoor_hero.tick(dt)
	indoor_hero.step(run.position_inside)
	draw_texture_rect(room_texture,Rect2(0,0,1536,1024),false)
	if run.has_errand(room_id) or run.tale and room_id==run.plan.room and room_id in [6,17]:
		_indoor_loot()
	if run.room.chest.is_finite():
		red_box(run.room.chest,room_id in run.opened,false,run.tale!=null and room_id in Run.Indoor.TREASURE)
	for door in [run.room.front,run.room.side]:
		var p: Vector2=door+Vector2(0,32)
		p.y=clampf(p.y,222,815)
		p.x=clampf(p.x,65,1450)
		text("正门" if door==run.room.front else "侧门",p.x,p.y,23,GOLD,true,6)
	shadow(indoor_hero.pos,34)
	art.person(self,indoor_hero,indoor_hero.pos,indoor_hero.height)
	draw_set_transform(Vector2.ZERO)


func _indoor_loot() -> void:
	shadow(run.room.loot,39)
	var center := run.room.loot-Vector2(0,32+3*sin(elapsed_ui*3))
	var label := run.house_item(room_id)
	if run.early_visit(room_id):
		icon(15,center,82)
		text(label,center.x,center.y-57,23,PAPER,true,6)
		return
	match room_id:
		2: icon(14,center,68)
		4: prop(5,run.room.loot,102)
		7: icon(10,center,74)
		9,14: icon(9,center,76)
		10: icon(12,center,68)
		13: icon(11,center,70)
		16,17: icon(15,center,82)
		_: item([12,9,0,15,0,5,2,0,12,0,0,8,4,0,0,13,0,0][room_id],center,83)
	text(label,center.x,center.y-57,23,PAPER,true,6)

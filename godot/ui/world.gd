extends Node2D

const C := preload("res://game/catalog.gd")
const Art := preload("res://ui/art.gd")
const Town := preload("res://game/town.gd")
const Actor := preload("res://game/actor.gd")
const Game := preload("res://game/adventure.gd")
const Combat := preload("res://game/combat.gd")
const Facades := preload("res://ui/facades.gd")
const ElementArt := preload("res://ui/element_art.gd")
# 保留场景中的物件用途和碰撞，只替换对应的图集。
const MARKET := {"street-0":0,"street-1":1,"street-3":2,"street-8":3,"street-11":4,
	"street-15":5,"moving-5":6,"rail-5":7,"moving-8":8}
const PAVILIONS := {"major-7":0,"major-6":1,"moving-6":2,"major-5":3,"major-8":4,"rail-8":5}
const PLANKS := preload("res://art/terrain/planks.webp")
const STONE := preload("res://art/terrain/stone.webp")
const WATER := preload("res://art/terrain/water.webp")
const VIEW := Rect2(Vector2(-60,-60),C.OUTDOORS+Vector2(120,210))
var star_points := PackedVector2Array([Vector2(0,-1),Vector2(0.23,-0.24),Vector2(1,0),Vector2(0.23,0.24),
	Vector2(0,1),Vector2(-0.23,0.24),Vector2(-1,0),Vector2(-0.23,-0.24)])
var extent := C.OUTDOORS
const CONFETTI := [Color("ffc936"),Color("ff6767"),Color("44dfdd"),Color("a4d956"),Color("c57add")]
var art: Art
var facades: Facades
var game: Game
var camera := Vector2.ZERO
var floor_layer := Sprite2D.new()
var floor_shader := ShaderMaterial.new()
var inside := Sprite2D.new()
var shadow := GradientTexture2D.new()
var current_room := -2
var t := 0.0
var is_debug := false
var fairy := Vector2.INF
var is_guarding := false

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	floor_shader.shader=preload("res://art/terrain/valley.gdshader")
	for pair in [["stones","stone"],["water","water"],["dirt","earth"],["cliffs","cliff"],["grass","grass"]]:
		floor_shader.set_shader_parameter(pair[0],load("res://art/terrain/"+pair[1]+".webp"))
	floor_shader.set_shader_parameter("extent",C.SIZE)
	floor_layer.texture=preload("res://art/terrain/roads.png")
	floor_layer.centered=false
	floor_layer.scale=C.SIZE/floor_layer.texture.get_size()
	floor_layer.material=floor_shader
	floor_layer.show_behind_parent=true
	add_child(floor_layer)
	var detail := ShaderMaterial.new()
	detail.shader=preload("res://art/rooms/detail.gdshader")
	inside.material=detail
	inside.centered=false
	inside.show_behind_parent=true
	add_child(inside)
	shadow.width=256
	shadow.height=256
	shadow.fill=GradientTexture2D.FILL_RADIAL
	shadow.fill_from=Vector2(0.5,0.5)
	shadow.fill_to=Vector2(1,0.5)
	var colors := Gradient.new()
	colors.offsets=PackedFloat32Array([0.0,0.55,0.78,1.0])
	colors.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0.91),Color(1,1,1,0.63),Color(1,1,1,0)])
	shadow.gradient=colors

func _exit_tree() -> void:
	if facades:
		facades.finish_loading()

func follow(dt: float, snap := false) -> void:
	if not game:
		return
	var battle := game.fight
	if not facades:
		facades=Facades.new()
	if game.room_id<0:
		facades.prepare(game.town,battle.hero.pos)
	elif game.room_id!=current_room:
		# 从室内读入或直接抵达门口时，利用进屋过渡准备门外的建筑。
		facades.prepare(game.town,C.door(game.room_id))
	t=battle.time
	if game.room_id!=current_room:
		snap=true
		current_room=game.room_id
		floor_layer.visible=current_room<0
		inside.visible=current_room>=0
		if current_room>=0:
			inside.texture=facades.get_texture("res://art/rooms/room%d.webp"%current_room)
			inside.scale=battle.map.bounds.size/inside.texture.get_size()
		else:
			inside.texture=null
		extent=C.OUTDOORS if current_room<0 else C.INDOORS
		scale=C.SCREEN/extent
	var end := battle.map.bounds.size-extent
	var center := battle.hero.pos
	# 走近高地标时稍稍向前看，让风车、钟楼和摩天轮露出来。
	if current_room<0 and game.stage<0 and game.zone in [0,4,5,7,9]:
		var lift: float = {0:148.0,4:144.0,5:118.0,7:77.0,9:162.0}[game.zone]
		center.y-=lift*(1.0-smoothstep(152,592,center.distance_to(C.zone(game.zone))))
	# 到正门时向屋顶多看一点，角色仍在字幕与任务栏之间。
	if current_room<0 and game.stage<0:
		for id in C.HOUSES.size():
			var distance := battle.hero.pos.distance_to(C.door(id))
			if distance<485:
				var rise := clampf(float(C.HOUSES[id][5])-298,148,188)
				var lift := rise*(1.0-smoothstep(70,485,distance))
				center.y=minf(center.y,battle.hero.pos.y-lift)
	# 大脚怪在北侧时，给它的头部和脚下的预警圈都留出视野。
	if game.stage==11 and current_room<0 and not game.is_paused_wave:
		for enemy in battle.enemies:
			if enemy.kind=="boss" and enemy.is_awake:
				var delta := enemy.pos-center
				center.x+=clampf(delta.x*0.22,-119,119)
				center.y+=clampf(delta.y*0.55-52,-218,105)
				break
	var target := (center-extent*0.5).clamp(Vector2.ZERO,end)
	if snap or target.distance_to(camera)>450:
		camera=target
	else:
		camera=camera.lerp(target,1.0-exp(-dt*14))
	_move_fairy(dt,snap)
	inside.position=-camera
	floor_layer.position=-camera
	floor_shader.set_shader_parameter("phase",t)
	queue_redraw()

func _draw() -> void:
	if not game:
		return
	var battle := game.fight
	facades.in_frame.clear()
	var items := []
	if current_room<0:
		_bridges()
		_millrace()
		_railway()
		items=game.town.visible(camera,extent)
		for obj in items:
			if obj.depth<0:
				_prop(obj)
		_movable(items)
		_revival()
	else:
		_boxes()
	_guidance()
	for z in battle.enemies:
		if z.is_awake and VIEW.has_point(z.pos-camera-Vector2(0,30)):
			items.append({"actor":z,"depth":z.pos.y})
	items.append({"actor":battle.hero,"depth":battle.hero.pos.y})
	items.sort_custom(func(a,b): return a.depth<b.depth)
	ElementArt.preview(self,battle,camera)
	for obj in items:
		if obj.has("actor") and obj.actor!=battle.hero:
			_danger(obj.actor)
	for obj in items:
		if obj.has("actor"):
			_actor(obj.actor)
		elif obj.depth>=0:
			_prop(obj)
	_markers()
	_shots()
	ElementArt.paint(self,battle,camera,art)
	_particles()
	_fairy()
	if is_debug:
		for rect in battle.map.obstacles:
			var view := Rect2(rect.position-camera,rect.size)
			if VIEW.intersects(view):
				draw_rect(view,Color(1,0,0,0.28))

func _bridges() -> void:
	for b in C.BRIDGES:
		var center := C.world(b[0],b[1])-camera
		var size := C.world(b[2],b[3])
		var box := Rect2(center-size/2,size)
		if not VIEW.intersects(box.grow(380)):
			continue
		var is_wood: bool = b[1] in [393,521]
		for j in range(64):
			var p := center+Vector2(sin(j*14.5)*567,cos(j*3.5)*680)
			var shine := sin(t*2.8+j*51)
			if shine>0.6 and VIEW.has_point(p) and not box.has_point(p):
				_star(p,3.8+shine*2,Color(0.84,1,1,(shine-0.6)*2))
		draw_rect(Rect2(box.position+Vector2(9,34),box.size),Color("0f424363"))
		var count := ceili(size.x/(352.0 if is_wood else 760.0))
		var tile := Vector2(size.x/count,size.y)
		for i in count:
			draw_texture_rect(PLANKS if is_wood else STONE,Rect2(box.position+Vector2(tile.x*i,0),tile+Vector2(0.5,0)),false,Color("e0d1bd") if is_wood else Color("eaeaff"))
		if is_wood:
			for j in range(0,int(size.x),135):
				for dy in [14,size.y-14]:
					draw_circle(box.position+Vector2(j+25,dy),3,Color("704226"))
		else:
			for j in [17,size.y-17]:
				draw_line(box.position+Vector2(0,j),box.position+Vector2(size.x,j),Color("6a483994"),8)
				draw_line(box.position+Vector2(0,j-4),box.position+Vector2(size.x,j-4),Color("fff8cf"),3)
		for side in [-1,1]:
			draw_line(center+Vector2(-size.x/2,side*size.y/2),center+Vector2(size.x/2,side*size.y/2),Color("735339"),8)

func _millrace() -> void:
	var center := C.zone(7)-camera+Vector2(0,256)
	var rect := Rect2(center-Vector2(879,0),Vector2(1758,131))
	if not VIEW.intersects(rect):
		return
	var running: bool = game.cooldowns.get("valve",0)>3.0
	draw_texture_rect(WATER,rect,false)
	for j in 108:
		var p := rect.position+Vector2(fposmod(float(j*53)+t*82,rect.size.x),fposmod(j*17.1,122)+5)
		var alpha := 0.39+sin(j+t*2.7)*0.23
		draw_line(p,p+Vector2(35 if running else 12,1),Color(0.81,1,1,alpha),3 if running else 2,true)
	for y in [0,123]:
		for j in range(0,1758,52):
			var p := rect.position+Vector2(j,y)
			draw_rect(Rect2(p,Vector2(51,20)),Color("8e7256"))
			draw_rect(Rect2(p-Vector2(0,9),Vector2(51,18)),Color("e1be81").darkened(0.09*absf(sin(j))))
			draw_line(p-Vector2(0,9),p+Vector2(51,-9),Color("fff4d5"),3)
	draw_texture_rect(PLANKS,Rect2(center-Vector2(116,15),Vector2(232,170)),false,Color("f0e1cc"))
	for dir in [-1,1]:
		var side := center+Vector2(dir*116,0)
		draw_line(side-Vector2(0,11),side+Vector2(0,146),Color("653d28"),8)
		for dy in [0,120]:
			draw_circle(side+Vector2(0,dy),11,Color("935424"))
			draw_circle(side+Vector2(0,dy-3),8,Color("e9ae66"))

func _railway() -> void:
	var y := Town.RAIL_Y-camera.y
	if y>extent.y+60 or y< -80:
		return
	draw_rect(Rect2(0,y-33,extent.x,90),Color("8e7d66"))
	for x in range(-int(camera.x)%43,int(extent.x)+50,43):
		draw_rect(Rect2(x,y-32,26,88),Color("644231"))
	for dy in [-17,40]:
		draw_rect(Rect2(0,y+dy,extent.x,10),Color("383c44"))
		draw_rect(Rect2(0,y+dy,extent.x,4),Color("e2dcc7"))

func _movable(items: Array) -> void:
	for key in ["latch","garden"]:
		var point: Vector2 = game.town.movable[key]
		if game.town.gates.has(key) and VIEW.has_point(point-camera):
			items.append({"art":"rail","index":4,"pos":point,"width":150.0,"depth":point.y,"shadow":true,"tint":Color.WHITE})
	if not game.run.is_cart_moved and VIEW.has_point(game.town.movable.cart-camera):
		var p: Vector2 = game.town.movable.cart
		items.append({"art":"street","index":3,"pos":p,"width":168.0,"depth":p.y,"shadow":true,"tint":Color.WHITE})
	for bale in game.hay:
		if (bale.cd==0 or bale.life>0) and VIEW.has_point(bale.pos-camera):
			items.append({"art":"forest","index":12,"pos":bale.pos,"width":93.0,"depth":bale.pos.y,"shadow":true,"tint":Color.WHITE})

func _shadow(p: Vector2, w: float, h: float, opacity := 0.22) -> void:
	var span := Vector2(w,h)
	draw_texture_rect(shadow,Rect2(p-span*0.5,span),false,Color(0.15,0.095,0.04,opacity*1.55))

func _prop(item: Dictionary) -> void:
	var pos: Vector2 = item.pos-camera
	var w: float = item.width
	var tint: Color = item.tint
	var name_id: String=item.art+"-"+str(item.index)
	var sheet: String=item.art
	var index: int=item.index
	if name_id in MARKET:
		sheet="market"
		index=MARKET[name_id]
	elif name_id in PAVILIONS:
		sheet="pavilions"
		index=PAVILIONS[name_id]
	var detailed := facades.faces.has(name_id)
	if item.shadow:
		_shadow(pos+Vector2(w*0.03,-w*0.035),w*0.93,minf(w*0.31,124.0))
	if item.depth>0:
		var rel := game.fight.hero.pos-camera-pos
		var height: float
		if detailed:
			height=w*facades.faces[name_id].ratio
		else:
			var src: Rect2 = art.regions[sheet][index]
			height=w*src.size.y/src.size.x
		if rel.y<=0 and rel.y>-height-18 and absf(rel.x)<w*0.52+12:
			tint.a=0.20
		elif height>94 and w>84:
			for z in game.fight.enemies:
				if not z.is_awake or z.hp<=0 or z.pos.distance_squared_to(game.fight.hero.pos)>720*720:
					continue
				var offset := z.pos-camera-pos
				if offset.y<=0 and offset.y>-height+8 and absf(offset.x)<w*0.48:
					tint.a=0.38
					break
	if item.art=="major" and item.index in [4,5,8] and not game.run.is_fair:
		tint*=Color("c2cad8")
	if item.art=="decor" and item.index==3 and game.run.lights.has(4):
		pos.x+=sin(pos.x*0.007+t*2.6)*5
	if detailed:
		facades.draw(self,name_id,pos,w,tint)
	else:
		art.sprite(self,sheet,index,pos,w,tint)
	_machinery(item,pos,w,tint)

func _rotor(id: int, axle: Vector2, radius: float, angle: float, tint: Color) -> void:
	draw_set_transform(axle,angle)
	facades.draw(self,"moving-"+str(id),Vector2(0,radius),radius*2,tint)
	draw_set_transform(Vector2.ZERO)

func _machinery(item: Dictionary, p: Vector2, w: float, tint: Color) -> void:
	if item.art=="street" and item.index==8 and game.run.lights.has(5):
		var clock: float=t-game.lit_at.get(5,-50.0)
		if clock>fposmod(item.pos.x*0.004,1.8):
			_halo(p+Vector2(0.216,-0.99)*w,18,tint.a)
	if item.art=="shops" and game.run.lights.has(5):
		var clock: float=t-game.lit_at.get(5,-50.0)
		if clock>fposmod(item.pos.x*0.004,2.2):
			for side in [-1,1]:
				_halo(p+Vector2(side*0.214,-0.28)*w,31,tint.a*0.72)
	if item.art=="moving" and item.index==0:
		var angle := t*0.85 if game.run.lights.has(4) else 0.03*sin(t*1.3)
		_rotor(1,p+Vector2(0,-0.667)*w,w*0.61,angle,tint)
	elif item.art=="buildings" and item.index==2:
		var speed := 0.95 if game.run.lights.has(7) or game.cooldowns.get("valve",0)>3 else 0.0
		for side in [-1,1]:
			_rotor(2,p+Vector2(side*0.298,-0.142)*w,w*0.15,t*speed,tint)
			if speed>0:
				for j in 13:
					var phase := fposmod(t*1.8+j*0.41,1.0)
					var drop := p+Vector2(side*0.298,-0.035)*w+Vector2(sin(j*4)*48+phase*51,-sin(phase*PI)*32+phase*14)
					draw_circle(drop,2.7,Color(0.85,1,1,tint.a*sin(phase*PI)),true,-1,true)
	elif item.art=="buildings" and item.index==1 and game.run.lights.has(5):
		var dial := p+Vector2(0,-w*0.46)
		_halo(dial,w*0.12,tint.a*0.52)
		for k in [-1,1]:
			if t-game.lit_at.get(5,-50.0)>0.65+k*0.39:
				_halo(p+Vector2(k*0.31,-0.47)*w,15,tint.a)
		for j in 12:
			_star(dial+Vector2.RIGHT.rotated(TAU*j/12.0)*w*0.13,3.4+2*sin(t*4+j),Color("fffac1"))
	elif item.art=="major" and item.index==4 and game.run.is_fair:
		var axle := p+Vector2(0,-w*0.607)
		_halo(axle,w*0.15,0.7)
		for k in 7:
			var a := TAU*k/7+t*0.49-PI/2
			var star := axle+Vector2.RIGHT.rotated(a)*w*0.342
			_star(star,11.5,Color("fffda5"))
			draw_line(axle,star,Color("fff0af8f"),1.8,true)
		for j in 48:
			var dot := axle+Vector2.RIGHT.rotated(TAU*j/48.0)*w*0.342
			var phase := 0.5+sin(t*4-j*0.35)*0.5
			draw_circle(dot,8.0+phase*4,Color(1,0.9,0.31,0.12+0.15*phase))
			draw_circle(dot,3.0+phase*2,Color("fffddd"))
	elif item.art=="major" and item.index==0:
		for j in 13:
			var phase := fmod(j*0.22+t*0.81,1.0)
			var point := p+Vector2(sin(j*9.1)*phase*0.38,-0.37+phase*0.22-sin(phase*PI)*0.29)*w
			draw_circle(point,2.7,Color(0.79,1,1,0.84*sin(phase*PI)))

func _halo(p: Vector2, size: float, alpha: float) -> void:
	for j in range(4,0,-1):
		draw_circle(p,size*j*0.54,Color(1,0.76,0.14,(5-j)*0.035*alpha))
	draw_circle(p,size*0.50,Color(1,0.93,0.56,0.51*alpha),true,-1,true)

func _revival() -> void:
	var run := game.run
	if 4 in run.lights and game.zone==4:
		var time_since: float=t-game.lit_at.get(4,-50.0)
		for i in 92:
			var p := C.zone(4)-camera+Vector2((i*337)%1920-960,(i*197)%944-472)
			if time_since<absf(p.x+camera.x-C.zone(4).x)/510 or not VIEW.has_point(p):
				continue
			if absf(p.x+camera.x-C.zone(4).x)<480 and absf(p.y+camera.y-C.zone(4).y)<340:
				continue
			var breeze := sin(t*2.2+p.x*0.009+i*0.3)
			var head := p+Vector2(breeze*9,-14-5*breeze)
			draw_line(p,head,Color("6c9a3d"),2.4,true)
			for petal in 5:
				draw_circle(head+Vector2.RIGHT.rotated(petal*TAU/5)*4,3.9,Color("ffafaa") if i%3==0 else Color("fffad8"))
			draw_circle(head,3,Color("ffc932"))
	if 7 in run.lights:
		var bank := C.river_x((camera.y+extent.y/2)/C.SCALE.y)*C.SCALE.x
		var is_mill := game.fight.hero.pos.distance_to(C.zone(7))<1450
		var first := floori((camera.y-96)/24.0)
		if is_mill or absf(bank-camera.x-extent.x/2)<2050:
			for j in 56:
				var p := C.zone(7)+Vector2((j*251)%1780-890,233+sin(j*11)*71)
				if not is_mill:
					var index := first+j
					p.y=index*24+sin(index*31.0)*18
					p.x=(C.river_x(p.y/15)+(1 if index%2 else -1)*(24+5*sin(index*0.64)))*25
				var phase := j if is_mill else first+j
				p+=Vector2(sin(t*1.1+phase*73)*21,-26+sin(t*1.43+phase)*21)-camera
				if VIEW.has_point(p):
					var pulse := sin(t*2+phase*0.97)*0.5+0.5
					draw_circle(p,9+pulse*5,Color(0.78,1,0.19,pulse*0.27))
					draw_circle(p,2.0+pulse*2,Color(1,1,0.71,0.54+pulse*0.45),true,-1,true)
	if run.is_fair and game.zone==9:
		for i in 38:
			var phase := fposmod(t*0.23+i*0.61,1)
			var p := C.zone(9)-camera+Vector2(i*383%1450-725+sin(t+i)*34,-280+phase*640)
			draw_set_transform(p,phase*TAU*2+i)
			draw_rect(Rect2(-3,-5,6,11),Color(CONFETTI[i%5],sin(PI*phase)))
		draw_set_transform(Vector2.ZERO)

func _actor(a: Actor) -> void:
	var battle := game.fight
	var hero := battle.hero
	var p := a.pos-camera
	var h := a.height
	var is_hero := a==hero
	if is_hero:
		draw_set_transform(p,0,Vector2(1,0.47))
		draw_arc(Vector2.ZERO,h*0.37,0,TAU,48,Color("fff7be"),4,true)
		draw_set_transform(Vector2.ZERO)
	if a.kind=="frog" and a.windup>0 and a.windup<0.51:
		var progress := 1.0-a.windup/0.51
		p=p.lerp(a.aim-camera,progress)
		_shadow(p,h*0.57,h*0.18,0.25)
		p.y-=sin(progress*PI)*115
	else:
		_shadow(p,h*0.62,h*0.19,0.3)
	if a.is_walking:
		p.y-=absf(sin(a.stride*TAU))*h*0.037
	elif a.freeze<=0:
		h+=sin(t*3.6+a.origin.x)*1.3
	var tint := Color.WHITE
	if a.freeze>0:
		tint=Color("95eaff")
	if a.hurt>0:
		tint=Color(1.75,0.67,0.56)
	if is_hero and battle.invulnerable>0 and battle.invulnerable<=1.5:
		tint.a=0.60+absf(sin(t*16))*0.4
	if is_hero and battle.dodge_left>0:
		ElementArt.dodge(self,battle,p,art)
		return
	if a.chill>0:
		tint=Color("85c5ff")
	art.person(self,a,p,h,tint)
	if a.mark>0:
		_star(p-Vector2(0,h+20),12+sin(t*14)*3,ElementArt.BOLT)
	if a.burn>0:
		for j in 5:
			var rise := fposmod(t*2.1+j*0.4,1.0)
			var q := p+Vector2(sin(j*7.9+t*3)*18,-rise*h)
			draw_circle(q,9*(1-rise),Color("ff6026"))
			draw_circle(q,5*(1-rise),Art.GOLD)
	if is_hero:
		var hero_info := game.run.hero()
		if a.attack<=0 and (game.run.hero_id!=0 or battle.shots.is_empty()):
			var offset := Vector2(0.27 if a.face.x>=0 else -0.27,-0.41)
			art.item(self,hero_info.icon,p+offset*h,h*0.31,sin(t*2)*0.18)
		if game.run.shields>0:
			draw_arc(p-Vector2(0,h*0.45),h*0.55,0,TAU,48,Color("96fcffb0"),3,true)
	elif a.kind!="boss" and (a.hp<a.maximum or a.is_elite):
		var w := h*0.59
		var bar := p-Vector2(w/2,h+12)
		draw_rect(Rect2(bar-Vector2(2,2),Vector2(w+4,9)),Art.INK)
		draw_rect(Rect2(bar,Vector2(w*float(a.hp)/a.maximum,5)),Color("ffcd43") if a.is_elite else Color("f86556"))
	if a.expose>0 or a.freeze>0:
		for j in range(3):
			var angle := j*TAU/3.0+t*5.0
			_star(p+Vector2(cos(angle)*26,-h-18+sin(angle)*8),8,Art.GOLD if a.freeze<=0 else Color("86ecff"))
	if a.kind=="drum" and a.freeze<=0:
		for j in range(2):
			var wave := fmod(t*1.8+j*0.5,1.0)
			draw_arc(p-Vector2(0,h*0.47),21+wave*41,-1.2,0.42,16,Color(1,0.57,0.12,1-wave),4,true)

func _danger(z: Actor) -> void:
	if z.windup<=0:
		return
	var radius := Combat.radius(z.attack_kind)
	var fraction := 1.0-z.windup/z.duration
	var a := z.pos-camera
	var b := z.aim-camera
	var red := Color("ed3626")
	if z.attack_kind in ["rush","dash"] and a.distance_to(b)>0.5:
		var n := a.direction_to(b).orthogonal()*radius
		draw_colored_polygon(PackedVector2Array([a+n,b+n,b-n,a-n]),Color(1,0.09,0.01,0.21+fraction*0.20))
		draw_line(a+n,b+n,red,4,true)
		draw_line(a-n,b-n,red,4,true)
		draw_line(a,a.lerp(b,fraction),Color("ffebad"),4,true)
	else:
		draw_circle(b,radius,Color(0.98,0.1,0.05,0.15+fraction*0.13))
		draw_arc(b,radius,0,TAU,80,red,4,true)
		draw_arc(b,radius-6,-PI/2,-PI/2+TAU*fraction,80,Color("fff0bf"),4,true)
		if z.attack_kind=="orange":
			art.item(self,15,Combat.orange_pos(z)-camera,41,fraction*5)

func _shots() -> void:
	var info := game.run.hero()
	for shot in game.fight.shots:
		var v: Vector2 = shot.velocity.normalized()
		var p: Vector2 = shot.pos-camera-Vector2(0,game.fight.hero.height*0.45)
		for j in range(1,6):
			draw_circle(p-v*float(j*9),12.0-j*1.75,Color(Color(info.color),0.54-j*0.08))
		art.item(self,info.icon,p,game.fight.shot_size(),shot.age*14 if info.icon!=2 else 0.0)

func _star(p: Vector2, size: float, col: Color) -> void:
	if size<0.2 or col.a<=0:
		return
	draw_set_transform(p,0,Vector2.ONE*size)
	draw_colored_polygon(star_points,col)
	draw_set_transform(Vector2.ZERO)

func _particles() -> void:
	for fx in game.fight.effects:
		var p: Vector2 = fx.pos-camera
		var f: float = 1.0-fx.life/fx.duration
		var col := Color(fx.color,minf(1.0,fx.life*6))
		match fx.kind:
			"ice","blossom","snow": ElementArt.particles(self,fx,p,f)
			"ring":
				draw_arc(p,fx.size*sqrt(f),0,TAU,72,col,4,true)
			"flash":
				_star(p,fx.size*(1-f),col)
			"text":
				art.label(self,fx.label,p-Vector2(0,43*f),int(fx.size),col,true,5)
			"paper":
				for n in range(20):
					var a: float = n*2.4+fx.seed
					var pt: Vector2 = p+Vector2.RIGHT.rotated(a)*(0.4+n%5*0.17)*fx.size*sqrt(f)+Vector2(0,128*f*f-70*f)
					draw_set_transform(pt,a+f*10)
					draw_rect(Rect2(-4,-3,9,6),Color(CONFETTI[n%5],col.a))
				draw_set_transform(Vector2.ZERO)

func _move_fairy(dt: float, snap: bool) -> void:
	var f := game.fight
	var p := f.hero.pos
	is_guarding=game.stage>=0 and not game.is_paused_wave or f.enemies.any(func(z):return z.is_awake and z.hp>0 and z.pos.distance_to(p)<238)
	var goal := game.next_point
	if is_guarding or game.is_blocked or game.guide.is_empty():
		goal=p+Vector2(-94 if f.hero.face.x>=0 else 94,-72)
	elif game.route_length<130:
		goal=game.target()+Vector2(64*cos(t*1.7),-54+22*sin(t*1.7))
	else:
		goal=p.move_toward(goal,264)
	goal-=Vector2(0,54)
	goal=goal.clamp(camera+Vector2(65,202),camera+extent-Vector2(65,164))
	if snap or not fairy.is_finite() or goal.distance_to(fairy)>810:
		fairy=goal
	else:
		fairy=fairy.lerp(goal,1-exp(-dt*8))

func _guidance() -> void:
	if game.guide.is_empty() or is_guarding or game.is_blocked:
		return
	var p := game.fight.hero.pos
	var left := 41+fmod(t*56,48.0)
	var index := 0
	var distance := 0.0
	for i in mini(game.guide.size(),20):
		var to := game.guide[i]
		var span := p.distance_to(to)
		while left<span and distance+left<570:
			var at := p.move_toward(to,left)-camera
			var width := 4.7+sin((distance+left)*0.026-4*t)*1.5
			if index%4==1:
				var direction := p.direction_to(to)
				var side := direction.orthogonal()*10
				var tail := at-direction*7
				var arrow := PackedVector2Array([tail+side,at+direction*6,tail-side])
				draw_polyline(arrow,Color("824928e8"),10,true)
				draw_polyline(arrow,Color("ffda59"),6,true)
				draw_polyline(arrow,Color("fff9c5"),2,true)
			else:
				draw_circle(at,width+3,Color("a054238f"))
				draw_circle(at,width,Color("ffe16c"),true,-1,true)
				_star(at,width+2.8,Color("fff9c5"))
			index+=1
			left+=48
		distance+=span
		if distance>=570:
			break
		left-=span
		p=to

func _fairy() -> void:
	if not fairy.is_finite():
		return
	var pos := fairy-camera+Vector2(3*sin(t*3.8),8*sin(t*4.8))
	var size := 43.0 if is_guarding else 61.0
	for i in range(5,0,-1):
		draw_circle(pos,size*i*0.22,Color(1,0.74,0.08,0.055+(5-i)*0.016))
	for j in 7:
		var phase := fposmod(t*0.79+j*0.72,1)
		var point := pos+Vector2(sin(t*2+j*2.4)*size*0.63,phase*size-12)
		_star(point,4.9*(1-phase)+1,Color(1,0.92,0.4,1-phase))
	Art.companion(self,pos,size)

func _tag(text: String, at: Vector2, color := Art.GOLD) -> void:
	var width := art.width(text,17)+20
	art.panel(self,Rect2(at-Vector2(width/2,20),Vector2(width,28)),Art.DARK,9,color,1)
	art.label(self,text,at,17,color,true)

func _room_label(p: Vector2) -> Vector2:
	if p.x<372 and p.y<162:
		p.x+=82
		p.y=168
	elif absf(p.x-extent.x*0.5)<306 and p.y<132:
		p.x+=106 if p.x<extent.x*0.5 else -106
		p.y=139
	elif p.x>extent.x-300 and p.y<150:
		p.y=150
	return p

func _box_at(foot: Vector2, is_loot: bool, is_open: bool) -> void:
	var width := 72.0 if is_loot else 94.0
	var center := foot-Vector2(0,width*0.4)
	_shadow(foot,width*1.28,width*0.32,0.24)
	if not is_open:
		var pulse := 0.5+0.5*sin(t*3.2)
		var size := Vector2(2.12,1.73)*width*(1.0+pulse*0.15)
		var glow := Color("ffdf64") if not is_loot else Color("ffecac")
		draw_texture_rect(shadow,Rect2(center-size*0.5,size),false,Color(glow,0.46+0.23*pulse))
		for j in 6:
			var phase := fposmod(t*0.52+j*0.39,1.0)
			var at := center+Vector2(sin(j*8.1+t)*0.64,0.36-phase*1.31)*width
			_star(at,2+5*sin(phase*PI),Color(1,1,0.68,sin(phase*PI)))
		_star(foot-Vector2(0,width*0.9),width*(0.10+0.045*pulse),Color("fff9a2"))
	Art.casket(self,foot,width,is_loot,is_open)

func _boxes() -> void:
	var here := game.room_id
	var room := game.fight.map
	if room.chest.is_finite():
		_box_at(room.chest-camera,false,not game.has_chest())
	if here!=17:
		_box_at(room.loot-camera,true,here in game.run.supplies)

func _markers() -> void:
	var battle := game.fight
	if game.room_id>=0:
		_tag("正门",battle.map.front-camera+Vector2(-95,28))
		var exit_pos: Vector2=battle.map.side-camera-Vector2(0,36)
		_tag("上车" if game.room_id==17 and game.run.is_boss else "侧门",_room_label(exit_pos))
		if game.has_chest():
			var chest: Vector2=battle.map.chest-camera
			_tag("宝箱",_room_label(chest-Vector2(0,117)))
		if game.room_id!=17 and not game.run.supplies.has(game.room_id):
			var spot: Vector2 = battle.map.loot-camera
			_tag(C.HOUSES[game.room_id][3],_room_label(spot-Vector2(0,96)))
		return
	if not game.run.is_latch_open and VIEW.has_point(game.town.movable.latch-camera):
		_star(game.town.movable.latch-camera-Vector2(0,49),10+sin(t*5)*3,Art.GOLD)
	if game.town.gates.has("garden") and VIEW.has_point(game.town.movable.garden-camera):
		_tag("需要庭院钥匙",game.town.movable.garden-camera-Vector2(0,77))
	for j in C.HOUSES.size():
		var pos := C.door(j)-camera
		if VIEW.has_point(pos):
			var height := 232.0
			if j in [2,12,13]:
				height=298.0
			var label := pos-Vector2(0,height)
			if label.x>extent.x-275 and label.y<158:
				label.y=165
			_tag(C.HOUSES[j][0],label)
			_star(pos-Vector2(0,11),9+sin(t*4)*3,Art.GOLD)
		var side := game.town.back_doors[j]-camera
		if VIEW.has_point(side):
			_star(side,10,Color("87fef4"))
			if battle.hero.pos.distance_to(game.town.back_doors[j])<202:
				_tag("侧门",side-Vector2(0,31),Color("87fef4"))
	for id in C.STATIONS+[9]:
		var corner: Vector2 = game.town.devices[id]-camera
		if not VIEW.has_point(corner):
			continue
		var done: bool = game.run.lights.has(id) or (id==9 and game.run.is_fair)
		_tag("已点亮" if done else ("总开关" if id==9 else "电箱"),corner-Vector2(0,149),Color("94ffad") if done else Art.GOLD)
		if done:
			_star(corner-Vector2(0,76),18+sin(t*6)*3,Color("97ffd0"))
	if not game.run.is_key:
		for z in battle.enemies:
			if z.kind=="pot" and z.stage==0 and z.is_awake:
				art.item(self,4,z.pos-camera-Vector2(0,z.height+49+sin(t*4)*6),49)
	if game.zone==4:
		for bale in game.hay:
			if bale.cd==0 and VIEW.has_point(bale.pos-camera):
				_star(bale.pos-camera-Vector2(0,101),8+sin(t*4)*3,Art.GOLD)
	if game.zone in [5,7]:
		var is_valve := game.zone==7
		var key := "valve" if is_valve else "bell"
		var pos: Vector2 = game.town.devices[key]-camera
		if VIEW.has_point(pos):
			var cd: int = ceili(game.cooldowns.get(key,0))
			var hint := "开闸" if is_valve else "踩响金钟"
			_tag(str(cd)+" 秒" if cd>0 else hint,pos+Vector2(0,38),Art.CREAM if cd>0 else Art.GOLD)
	if game.key_pos.is_finite():
		art.item(self,4,game.key_pos-camera-Vector2(0,28+sin(t*4)*8),74)
		_star(game.key_pos-camera-Vector2(21,39),9,Color.WHITE)
	if game.zone==6:
		for j in C.RUINS.size():
			var p: Vector2 = C.zone(6)+C.RUINS[j]-camera
			_tag("已亮" if game.run.lanterns>j else str(j+1),p-Vector2(0,186),Color("bcfffe") if game.run.lanterns>=j else Art.CREAM)

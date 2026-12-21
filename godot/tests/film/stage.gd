extends Node2D

const Art := preload("res://ui/art.gd")
const Finale := preload("res://ui/finale.gd")
const C := preload("res://game/catalog.gd")
const SIZE := Vector2(1600,900)
const MID := SIZE*0.5
const SUN := Color("fff49c")
const PEACH := Color("ffb77d")
const TINT := Color("ffe9b5")
var art := Art.new()
var props := Finale.new()
var assets: String
var plates := {}
var time := 0.0
var duration := 0.0
var halo := GradientTexture2D.new()

func _ready() -> void:
	props.art=art
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	halo.width=256
	halo.height=256
	halo.fill=GradientTexture2D.FILL_RADIAL
	halo.fill_from=Vector2(0.5,0.5)
	halo.fill_to=Vector2(1,0.5)
	halo.gradient=Gradient.new()
	halo.gradient.offsets=[0,0.13,0.31,0.6,1.0]
	halo.gradient.colors=[Color.WHITE,Color(1,1,1,0.8),Color(1,1,1,0.36),Color(1,1,1,0.09),Color(1,1,1,0.0)]

func plate(key: String) -> Texture2D:
	if not plates.has(key):
		var image := Image.load_from_file(assets.path_join(key+".png"))
		image.generate_mipmaps()
		plates[key]=ImageTexture.create_from_image(image)
	return plates[key]

func _draw() -> void:
	camera()
	animate()
	draw_set_transform(Vector2.ZERO)
	var fade := 1.0-smoothstep(0,0.36,time)+smoothstep(duration-0.54,duration,time)
	if fade>0:
		draw_rect(Rect2(-SIZE,SIZE*3),Color("08191f",fade))

func animate() -> void:
	pass

func camera(at := MID, zoom := 1.0) -> void:
	var half := MID/zoom
	at=at.clamp(half,SIZE-half)
	scale=Vector2(get_viewport_rect().size)/SIZE*zoom
	position=(MID-at*zoom)*Vector2(get_viewport_rect().size)/SIZE

func background(key: String, tint := Color.WHITE) -> void:
	draw_texture_rect(plate(key),Rect2(Vector2.ZERO,SIZE),false,tint)

func glow(at: Vector2, radius: float, color: Color, intensity: float) -> void:
	if intensity>0 and radius>0:
		draw_texture_rect(halo,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.0),false,Color(color,intensity))

func star(at: Vector2, radius: float, color := SUN, alpha := 1.0) -> void:
	if alpha<=0 or radius<=0:
		return
	glow(at,radius*4,color,alpha*0.53)
	props.star(self,at,radius,Color(color,alpha))

func glint(at: Vector2, radius: float, t: float, color := SUN) -> void:
	star(at,radius*maxf(0,1-absf(t)*2),color)

func shadow(at: Vector2, width: float) -> void:
	props._shadow(self,at,width)

# 行走帧按脚走过的距离累计。跳起时影子仍落在地面。
func person(id: int, foot: Vector2, height: float, face := Vector2.DOWN, distance := -1.0,
		jump := 0.0, is_pointing := false, tint := Color.WHITE) -> void:
	var actor := props.family[id]
	actor.face=face
	actor.is_walking=distance>=0
	actor.stride=fposmod(distance/(height*0.86),1)
	actor.attack=1 if is_pointing else 0
	var lift := absf(sin(actor.stride*TAU))*height*0.036 if distance>=0 else 0.0
	shadow(foot,height*0.61-jump*0.35)
	art.person(self,actor,foot-Vector2(0,jump+lift),height,tint)

func hop(t: float, height := 50.0) -> float:
	return maxf(0,1-pow((t-0.26)/0.26,2))*height

func sprite(at: Vector2, span: float) -> void:
	for j in 9:
		var age := fposmod(time*1.9+j/9.0,1)
		var p := at+Vector2(-span*age,span*(0.26*age+0.14*sin(j+time*4)))
		star(p,span*0.05,SUN,1-age)
	glow(at,span*0.86,Color("ffbd4a"),0.58)
	Art.companion(self,at,span)

func petals(count: int, wind: float, size: float, color := Color("ffc1cd")) -> void:
	for i in count:
		var v := 0.7+0.1*(i%9)
		var x := fposmod(i*257.1+wind*(time*v)+35*sin(i+time*1.6),1750)-75
		var y := fposmod(i*137.9+time*v*72+14*sin(i+time*2),1030)-65
		var p := Vector2(x,y)
		var s := size*v
		var a := i+time*v
		var d := Vector2.RIGHT.rotated(a)*s
		var n := d.orthogonal()*cos(i+time*2.1)*0.54
		if n.length()>0.05:
			draw_colored_polygon(PackedVector2Array([p-d,p-0.37*d+n,p+0.44*d+0.82*n,p+d,p+0.3*d-n*0.84,p-0.6*d-n*0.82]),color)
		draw_line(p-d*0.9,p+d*0.8,Color("fff3ddad"),s*0.12,true)

func flock(t: float, start: Vector2, speed: Vector2, count := 12, span := 19.0) -> void:
	for i in count:
		var age := t-i*0.092
		if age<0:
			continue
		var v := 0.74+(i%7)*0.06
		var p := start+speed*age*v+Vector2(sin(i*2.0)*83,cos(i*7.1)*52+8*sin(3*age+i))
		p.y-=124*(1.0-exp(-age*0.55))
		var r := span*v*(0.45+0.55*minf(1,age*0.33))
		var angle := sin(age*10.2+i*0.4)*0.8-0.18
		var tip := Vector2.RIGHT.rotated(angle)*r
		for side in [-1,1]:
			var d := tip*Vector2(side,1)
			var wing := PackedVector2Array([p-Vector2(0,r*0.13),p+d*0.5-Vector2(0,r*0.25),p+d,p+d*0.43+Vector2(0,r*0.08),p+Vector2(0,r*0.12)])
			draw_colored_polygon(wing,Color("fff8df"))
			draw_line(p+d,p+Vector2(0,r*0.09),Color("a1c8d4"),r*0.09,true)
		draw_circle(p+Vector2(r*0.12,0),r*0.15,Color("fffde0"),true,-1,true)

func water(top: float, count: int, speed: float) -> void:
	for i in count:
		var y := top+fposmod(i*57.7,900-top)
		var x := fposmod(i*147.1+time*speed*(1+0.08*(i%5)),1712)-56
		var shine := maxf(sin(i+time*(1.35+i%4*0.4)),0)
		var offset := sin(time*1.9+i)*1.8
		var p := Vector2(x,y+offset)
		draw_line(p,p+Vector2((9+i%17)*shine,offset),Color(0.98,1,0.88,shine*0.62),2.0,true)
		if i%9==0:
			star(p,5.5,TINT,pow(shine,4))

func flash(t: float, color := TINT, strength := 0.35) -> void:
	var light := 1-smoothstep(0,0.32,absf(t))
	if light>0:
		draw_rect(Rect2(-SIZE,SIZE*3),Color(color,light*strength))

# 道具各有支点。吊钟绕上方的铜环摆，船绕吃水线起伏。
const MOMENTS := {
	"apple":[Rect2(77,48,468,514),Vector2(313,329)],
	"bell":[Rect2(648,5,576,615),Vector2(942,68)],
	"lantern":[Rect2(32,632,503,597),Vector2(291,941)],
	"boat":[Rect2(536,765,716,374),Vector2(894,1117)]
}

func prop(id: String, at: Vector2, width: float, angle := 0.0, tint := Color.WHITE) -> void:
	var region: Rect2=MOMENTS[id][0]
	var pivot: Vector2=MOMENTS[id][1]
	draw_set_transform(at,angle,Vector2.ONE*width/region.size.x)
	draw_texture_rect_region(plate("mementos"),Rect2(region.position-pivot,region.size),region,tint)
	draw_set_transform(Vector2.ZERO)

# 在原画的轮毂位置取出圆形轮面，按路程/半径计算转角。车轴、连杆另画。
func wheel(page: String, frame: int, at: Vector2, width: float, local: Vector2, radius: float,
		distance: float) -> void:
	var texture: Texture2D=art.pages[page]
	var region: Rect2=art.regions[page][frame]
	var origin := region.position+Vector2(0.5*region.size.x,region.size.y)
	var ring := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 64:
		var delta := Vector2.RIGHT.rotated(i*TAU/64.0)*radius
		ring.append(delta*width)
		uv.append((origin+(local+delta)*region.size.x)/texture.get_size())
	draw_set_transform(at+local*width,distance/(radius*width))
	draw_polygon(ring,PackedColorArray([Color.WHITE]),uv,texture)
	draw_set_transform(Vector2.ZERO)

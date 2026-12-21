extends RefCounted

# 取原立绘中独立的吊舱、星形轮心和支架。用半幅像素坐标，原点为车轴。
const Art := preload("res://ui/art.gd")
const IMAGE := preload("res://art/facades/major-4.webp")
const AXLE := Vector2(313.5,277)
const RADIUS := 238.0
const CARS := 8
const COLORS := [Color("fff49a"),Color("9afff3"),Color("ffabc5"),Color("ffdf68")]
var leg := PackedVector2Array([Vector2(297,276),Vector2(158,563),Vector2(146,565),Vector2(141,575),
	Vector2(128,582),Vector2(119,627),Vector2(221,627),Vector2(212,580),Vector2(209,572),Vector2(319,276)])
var cabin := PackedVector2Array([Vector2(305,40),Vector2(322,40),Vector2(324,60),Vector2(350,73),
	Vector2(378,74),Vector2(359,104),Vector2(363,121),Vector2(355,153),Vector2(324,165),
	Vector2(321,193),Vector2(306,193),Vector2(304,165),Vector2(275,154),Vector2(264,121),
	Vector2(268,104),Vector2(250,74),Vector2(277,73),Vector2(304,60)])
var hub := PackedVector2Array()
var leg_uv := PackedVector2Array()
var cabin_uv := PackedVector2Array()
var hub_uv := PackedVector2Array()

func _init() -> void:
	for i in 96:
		var a := TAU*i/96.0
		hub.append(AXLE+Vector2.RIGHT.rotated(a)*(71.0+5*cos(a*8)))
	leg_uv=_uv(leg,AXLE)
	cabin_uv=_uv(cabin,Vector2(314,44))
	hub_uv=_uv(hub,AXLE)

func _uv(poly: PackedVector2Array, origin: Vector2) -> PackedVector2Array:
	var uv := PackedVector2Array()
	for i in poly.size():
		uv.append(poly[i]/627.0)
		poly[i]-=origin
	return uv

# 起步时逐渐加速，之后匀速。支架静止，舱顶的挂点随轮缘转，舱底只轻微摇摆。
static func angle(t: float) -> float:
	return 0.46*(t-0.8*(1.0-exp(-t/0.8)))

func draw(node: CanvasItem, art: Art, foot: Vector2, width: float, t: float, tint := Color.WHITE, sisters: Texture2D=null) -> void:
	var scale := Vector2.ONE*width/576.0
	var center := foot-Vector2(0,348)*scale
	var turn := angle(t)
	var colors := PackedColorArray([tint])
	node.draw_set_transform(center,0,scale)
	for rim in [[257,37,"722428"],[257,32,"ffcc57"],[257,27,"b12418"],[257,20,"e84b2b"],[241,4,"fff29c"],[272,3,"fff29c"]]:
		node.draw_arc(Vector2.ZERO,rim[0],0,TAU,144,Color(rim[2])*tint,rim[1],true)
	for i in CARS:
		var spoke := Vector2.UP.rotated(turn+TAU*i/CARS)
		var end := spoke*RADIUS
		for beam in [[17,"742427"],[14,"ffba52"],[10,"ce3624"]]:
			node.draw_line(Vector2.ZERO,end,Color(beam[1])*tint,beam[0],true)
		node.draw_line(end,spoke.rotated(PI/CARS)*111,Color("ffcf61")*tint,3,true)
		node.draw_line(end,spoke.rotated(-PI/CARS)*111,Color("ffcf61")*tint,3,true)
	for i in 48:
		var bulb := Vector2.UP.rotated(turn+TAU*i/48.0)*257
		var light: Color=COLORS[(i/3)%4]
		var brightness := smoothstep(0.0,0.35,t-i/42.0)*(0.83+0.17*sin(4*t-i*0.58))
		node.draw_circle(bulb,8,Color("972921")*tint,true,-1,true)
		if brightness>0:
			node.draw_circle(bulb,18,Color(light,0.27*brightness)*tint)
		node.draw_circle(bulb,6.5,Color("c37d3d").lerp(light,brightness)*tint,true,-1,true)
		node.draw_circle(bulb,4,Color(Color.WHITE,brightness)*tint,true,-1,true)
	for side in [1,-1]:
		node.draw_set_transform(center,0,scale*Vector2(side,1))
		node.draw_polygon(leg,colors,leg_uv,IMAGE)
	for i in CARS:
		var a := turn+TAU*i/CARS
		var pivot := center+Vector2.UP.rotated(a)*RADIUS*scale
		node.draw_set_transform(pivot,0.042*sin(t*2.7+i)+0.026*sin(a),scale*0.84)
		if sisters and i==3:
			node.draw_texture_rect(sisters,Rect2(-73,-8,146,146),false,tint)
			continue
		node.draw_rect(Rect2(-30,48,60,51),Color("643431")*tint)
		# 车窗内轮流坐着一家人。人物和车厢使用同一挂点。
		var sheet: String=["little","sister","mom","dad"][i%4]
		var face: Rect2=art.regions[sheet][0]
		face.size.y*=0.51
		var span := face.size*41/face.size.y
		var x: float=-span.x*Art.PIVOTS[sheet][0]
		node.draw_texture_rect_region(art.pages[sheet],Rect2(Vector2(x,48+sin(t*3+i)),span),face,tint)
		node.draw_polygon(cabin,colors,cabin_uv,IMAGE)
	node.draw_set_transform(center,turn,scale)
	node.draw_polygon(hub,colors,hub_uv,IMAGE)
	node.draw_set_transform(Vector2.ZERO)

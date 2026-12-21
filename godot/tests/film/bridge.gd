extends "res://tests/film/stage.gd"

const BOARD := 220.0
const WRIST := Vector2(424,185)
const BODY := [Vector2(0,0),Vector2(385,0),Vector2(385,172),Vector2(406,172),Vector2(423,188),
	Vector2(454,190),Vector2(510,190),Vector2(510,627),Vector2(0,627)]
const HAND := [Vector2(387,96),Vector2(486,90),Vector2(484,181),Vector2(446,187),Vector2(407,190),Vector2(386,160)]
const SOUTH := Color("734325")
const HEIGHT := 654.0

func animate() -> void:
	if time>=7.24 and time<10.56:
		_wave()
	else:
		_cross()
	petals(26,93,8)
	flash(time-2.58,TINT,0.31)

func _cross() -> void:
	var t := time-2.52
	if t<0:
		var u := smoothstep(-2.52,0,t)
		camera(Vector2(506+578*u,579),1.88-u*0.42)
	elif time<7.24:
		camera(Vector2(552+113*t,506),1.31-0.14*smoothstep(0,4.6,t))
	else:
		camera(Vector2(929,472),1.18-0.18*smoothstep(10.56,13.0,time))
	background("river")
	water(467,203,-18)
	# 桥桩和阴影伸到水下，船在靠近镜头的一侧行驶。
	for j in 6:
		var x := 41+325*j
		draw_rect(Rect2(x-37,655,74,132),Color("482a25"))
		draw_rect(Rect2(x-32,655,58,132),SOUTH)
		draw_rect(Rect2(x-30,655,9,132),Color("996038"))
		for y in [726,748]:
			draw_rect(Rect2(x-40,y,80,13),Color("412d25"))
			draw_rect(Rect2(x-40,y,80,4),Color("c7964b"))
		for i in 6:
			var r := 37+fposmod(32*time+14*i,85)
			draw_line(Vector2(x-r,780+i*3),Vector2(x+r,779+i*3),Color("c8ffed",0.37*(1-i*0.12)),2.6,true)
	for j in 8:
		var x := j*BOARD
		art.sprite(self,"rail",4,Vector2(x+BOARD*0.5,537),BOARD+4)
		draw_texture_rect(Finale.PLANKS,Rect2(x,533,BOARD+1,HEIGHT-533),false,Color("f7d2ac"))
		draw_rect(Rect2(x,HEIGHT-1,BOARD+1,31),SOUTH)
		draw_rect(Rect2(x,HEIGHT-1,BOARD+1,6),Color("f0ad59"))
		draw_rect(Rect2(x,HEIGHT+21,BOARD+1,6),Color("572d1a"))
	if t>=0:
		var travel := minf(4.69,t)*269
		for i in 4:
			var id: int=[0,3,1,2][i]
			var end := 1110.0-216*i
			var x := minf(end,85+travel-i*232)
			var is_here := x>=end
			var face := Vector2.RIGHT if not is_here else Vector2(1,1)
			var jump := hop(time-10.87-0.16*i)
			person(id,Vector2(x,604+i%2*27),C.HERO_HEIGHT[id]*2.96,face,-1 if is_here else travel,
				jump,is_here and (time<7.22 or jump>0.1))
		var last_x := minf(215,-829+travel)
		var walk := 8*absf(sin(t*7.9)) if last_x<215 else 0.0
		shadow(Vector2(last_x,601),160)
		Art.figure(self,0,Vector2(last_x,601-walk),280)
		_aunt(Vector2(1350,617),305)
		flock(t,Vector2(394,247),Vector2(276,-1.5),13,24)
	for j in 8:
		var x := j*BOARD+BOARD*0.5
		var age := time-0.55-(j-1)*0.37 if j in [1,2,3,4,5] else 20.0
		if age< -0.41:
			continue
		var up := 473*pow(minf(age,0)/0.41,2)+14*hop(age*2.57,1)
		var base := Vector2(x,700-up)
		art.sprite(self,"market",6,base,BOARD+2)
		glint(base-Vector2(88,124),31,age-0.04)
		if age>=0 and age<0.6:
			for n in 7:
				var d := Vector2.UP.rotated(-1.1+n*0.35)*190
				star(base+Vector2(0,-54)+d*age+Vector2(0,191*age*age),7.7,SUN,1-age/0.6)
	for side in [-1,1]:
		art.sprite(self,"market",3,Vector2(800+778*side,609),198)
		art.sprite(self,"decor",4,Vector2(800+753*side,747),320)
	var at := Vector2(-188+time*145,861+4*sin(time*2.65))
	for i in 9:
		var start := at+Vector2(-65-i*28,7.4+i*1.75+sin(time*4+i)*4)
		draw_line(start,start-Vector2(42,3),Color("f1ffff",0.8-0.077*i),3.1,true)
	prop("boat",at,344,0.022*cos(time*2.65))
	var x := 255+time*430 if time<2.52 else 461+180*t
	if time>10.56:
		x=358+293*(time-10.56)
	sprite(Vector2(x,(423 if time<2.52 else 341)+29*cos(time*3.6)),114)

func _wave() -> void:
	var t := time-7.24
	camera(Vector2(824,439),1.10+0.091*smoothstep(0,3.45,t))
	background("river")
	water(474,162,-31)
	art.sprite(self,"market",3,Vector2(1392,694),288)
	for i in 6:
		draw_texture_rect(Finale.PLANKS,Rect2(i*300,690,301,251),false)
	_aunt(Vector2(941,797),647)
	# 从两个孩子肩后看去，乡亲在对面挥手。
	person(0,Vector2(300,976),566,Vector2(1,-1),-1,hop(t-1.59),t>1.04)
	person(3,Vector2(573,956),410,Vector2(1,-1),-1,hop(t-1.87),t>1.41)
	art.sprite(self,"decor",4,Vector2(1438,893),519)
	sprite(Vector2(538+39*sin(t*3),253+49*sin(t*2)),149)
	flock(t+1.16,Vector2(131,277),Vector2(263,-12),14,23)

func _aunt(foot: Vector2, height: float) -> void:
	shadow(foot,height*0.61)
	var ratio := height/627
	var anchor := foot-Vector2(255,627)*ratio
	for is_hand in [false,true]:
		var vertices := PackedVector2Array(HAND if is_hand else BODY)
		var uv := PackedVector2Array()
		for point in vertices:
			uv.append((Art.REGIONS[6].position+point)/Art.FRIENDS.get_size())
		var angle := 0.055+0.239*sin(time*7.8) if is_hand else 0.0
		draw_set_transform(anchor+(WRIST-WRIST.rotated(angle))*ratio,angle,Vector2.ONE*ratio)
		draw_polygon(vertices,PackedColorArray([Color.WHITE]),uv,Art.FRIENDS)
	draw_set_transform(Vector2.ZERO)

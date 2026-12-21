extends "res://tests/film/stage.gd"

const CAR_GAP := 1.01

func animate() -> void:
	if time>=5.64 and time<10.0:
		_family()
	else:
		_departure()
	flash(time-5.64,Color("fff2cd"),0.5)
	flash(time-10.0,Color("fff2cd"),0.29)

func _departure() -> void:
	var width := 964.0
	var front := 721+52*time+34*time*time
	var rail := 781.0
	var is_wide := time>=10
	if time<2.35:
		camera(Vector2(front+52,588-time*45),1.57-time*0.24)
	elif not is_wide:
		var t := time-2.35
		front=483+346*t+36*t*t
		width=632
		camera(Vector2(825,531),1.14-0.14*smoothstep(0,3.46,t))
	else:
		var t := time-10
		front=666+t*567
		rail=732
		width=358
		camera(MID,1.06-0.06*smoothstep(0,3,t))
	background("rail")
	glow(Vector2(449,260),294,Color("ffb346"),0.49)
	flock(time-1.41 if not is_wide else time-9.44,Vector2(291,211),Vector2(268,6),12,23)
	var q := width/640
	for i in 34:
		var x := 90*q*i
		draw_rect(Rect2(x,rail+8,51*q,22*q),Color("69361f"))
	draw_rect(Rect2(0,rail-3,1600,17*q),Color("432e27"))
	draw_rect(Rect2(0,rail-3,1600,6*q),Color("fdd476"))
	for i in range(3,-1,-1):
		var x := front-CAR_GAP*width*i
		if x< -width or x>1600+width:
			continue
		var at := Vector2(x,rail)
		shadow(at,width)
		if i>0:
			draw_line(at+Vector2(0.4,-0.087)*width,at+Vector2(0.61,-0.087)*width,Color("412b20"),width*0.031,true)
			_car(at,width,front)
		else:
			_head(at,width,front)
	if is_wide:
		for x in [71,388,735,1255,1551]:
			art.sprite(self,"forest",7,Vector2(x,1018),329)
		art.sprite(self,"market",3,Vector2(1415,846),206)
	else:
		art.sprite(self,"decor",4,Vector2(8,955),383)
		art.sprite(self,"decor",4,Vector2(1480,985),454)
		if time>=2.35:
			sprite(Vector2(145+346*(time-2.35),376+66*cos(time*3.05)),106)
	petals(43,-169,9.6,Color("ffd071"))

func _car(at: Vector2, width: float, distance: float) -> void:
	art.sprite(self,"rail",1,at,width)
	for x in [69,123,252,307]:
		wheel("rail",1,at,width,Vector2(x-189,-21)/378,0.049,distance)
	for i in 5:
		var lamp := at+Vector2(77+i*56-189,-106)*width/378
		glow(lamp,width*0.11,SUN,0.33+0.12*sin(i+time*5.5))

func _head(at: Vector2, width: float, distance: float) -> void:
	art.sprite(self,"rail",0,at,width)
	var ratio := width/378.0
	var axles := [Vector2(-57,-34),Vector2(5,-34),Vector2(60,-33)]
	# 两大轮同速，偏心轴带动连杆，第三个轮子由短臂带动。
	for i in 3:
		var center: Vector2=at+axles[i]*ratio
		var radius := (32 if i!=2 else 24)*ratio
		var turn := distance/radius
		draw_circle(center,radius,Color("2b2429"),true,-1,true)
		for spoke in 12:
			var d := Vector2.RIGHT.rotated(turn+TAU*spoke/12.0)
			draw_line(center,center+d*radius*0.91,Color("79736a"),3.7*ratio,true)
		draw_arc(center,radius*0.88,0,TAU,64,Color("b47225"),4*ratio,true)
		draw_arc(center,radius*0.92,0,TAU,64,Color("ffdc74"),1.7*ratio,true)
		draw_circle(center,radius*0.26,Color("c18532"),true,-1,true)
	var rod := Vector2.RIGHT.rotated(distance/(32*ratio))*12
	var tips := [at+(axles[0]+rod)*ratio,at+(axles[1]+rod)*ratio,at+axles[2]*ratio]
	for i in 2:
		draw_line(tips[i],tips[i+1],Color("5c3619"),11*ratio,true)
		draw_line(tips[i],tips[i+1],Color("da923a"),8*ratio,true)
		draw_line(tips[i]-Vector2(0,2*ratio),tips[i+1]-Vector2(0,2*ratio),Color("fff6a4"),2*ratio,true)
	for bolt in tips:
		draw_circle(bolt,8*ratio,Color("92551b"),true,-1,true)
		draw_circle(bolt,5*ratio,Color("fff1a4"),true,-1,true)
	glow(at+Vector2(143,-157)*ratio,53*ratio,Color("ffd461"),0.82)
	glow(at+Vector2(145,-157)*ratio,22*ratio,Color("fffbdf"),0.88)
	for i in 34:
		var age := fposmod(time+i*0.047,1.598)
		var velocity := 131 if time<2.35 else 263
		var steam := at+Vector2(96-velocity*age-18*age*age,-200-88*age+9*sin(i))*ratio
		var fade := 1-smoothstep(0.18,1.598,age)
		glow(steam,(16+56*age)*ratio,Color("fff7e9"),fade*0.85)
		glow(steam-Vector2(12,7)*ratio,(11+48*age)*ratio,Color.WHITE,fade*0.7)

# 爸爸手套、姐姐手掌各绕腕部转，不带动衣袖、窗框或远处的山。
const CAR := [
	Vector2(0,0),Vector2(55,0),Vector2(55,279),Vector2(92,359),Vector2(129,367),
	Vector2(154,356),Vector2(193,349),Vector2(206,304),Vector2(206,0),
	Vector2(1118,0),Vector2(1118,307),Vector2(1143,346),Vector2(1154,342),
	Vector2(1186,348),Vector2(1214,347),Vector2(1214,0),Vector2(1670,0),
	Vector2(1670,941),Vector2(0,941)]
const GLOVE := [Vector2(61,272),Vector2(111,230),Vector2(177,226),Vector2(206,311),
	Vector2(161,359),Vector2(146,370),Vector2(102,373),Vector2(72,330)]
# 沿着两根靠窗的手指留出指缝，避免带动后方的金色窗柱。
const PALM := [Vector2(1118,286),Vector2(1155,249),Vector2(1175,254),Vector2(1192,260),
	Vector2(1201,264),Vector2(1214,270),Vector2(1214,277),Vector2(1216,280),
	Vector2(1215,285),Vector2(1210,290),Vector2(1204,308),Vector2(1215,307),
	Vector2(1223,305),Vector2(1227,306),Vector2(1229,310),Vector2(1228,314),
	Vector2(1225,317),Vector2(1211,322),Vector2(1184,354),Vector2(1153,348)]
const DAD := Vector2(123,360)
const SISTER := Vector2(1170,344)

func _layer(points: PackedVector2Array, at: Vector2, ratio: float, pivot := Vector2.ZERO, angle := 0.0) -> void:
	var image := plate("windows")
	var uv := PackedVector2Array()
	for p in points:
		uv.append(p/image.get_size())
	draw_set_transform(at+(pivot-pivot.rotated(angle))*ratio,angle,Vector2.ONE*ratio)
	draw_polygon(points,PackedColorArray([Color.WHITE]),uv,image)

func _family() -> void:
	var t := time-5.64
	var u := smoothstep(0.08,4.51,t)
	# 后景的山谷、中景的树、近景的车窗用三个不同速度。
	draw_texture_rect(plate("rail"),Rect2(-16-126*t,-57,2250,1267),false)
	for i in 8:
		var x := 435+i*533-636*t
		art.sprite(self,"forest",3 if i%2==0 else 1,Vector2(x,803),418)
	var pos := Vector2(-23-43*u,-14+2.5*sin(20*t))
	var ratio := 1.037
	_layer(CAR,pos,ratio)
	# 车顶两段窗帘在活动的手掌上方。
	for strip in [PackedVector2Array([Vector2(55,0),Vector2(206,0),Vector2(206,199),
		Vector2(162,222),Vector2(96,240),Vector2(55,278)]),
		PackedVector2Array([Vector2(1118,0),Vector2(1214,0),Vector2(1214,269),Vector2(1179,250),Vector2(1118,229)])]:
		_layer(strip,pos,ratio)
	draw_set_transform(pos,0,Vector2.ONE*ratio)
	draw_texture_rect_region(plate("windows"),Rect2(1214,272,22,61),Rect2(1214,354,22,61))
	_layer(GLOVE,pos,ratio,DAD,sin(t*7.39)*0.216)
	_layer(PALM,pos,ratio,SISTER,-0.12+sin(t*8.19+1.12)*0.172)
	draw_set_transform(pos,0,Vector2.ONE*ratio)
	for x in [240,641,1031,1424]:
		glow(Vector2(x,207),124,Color("ffa635"),0.53+0.14*cos(t*3.9+x))
		glint(Vector2(x+158,708),18,t-x/455.0,Color.WHITE)
	if absf(t-1.33)<0.08 or absf(t-3.51)<0.076:
		for p in [Vector2(1042,419),Vector2(1098,411)]:
			draw_circle(p,18,Color("ffcc9d"),true,-1,true)
			draw_arc(p+Vector2(0,10),17,3.64,5.43,24,Color("4b2115"),4.3,true)
	draw_set_transform(Vector2.ZERO)
	glow(Vector2(37,103),274,Color("ffdc88"),0.30+0.13*sin(t*3.11))
	petals(39,-775,11,Color("ffd297"))
	for i in 4:
		var x := 2006+i*1740-1880*t
		art.sprite(self,"forest",8,Vector2(x,1169),521)

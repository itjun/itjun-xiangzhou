extends "res://tests/film/stage.gd"

const Wheel := preload("res://ui/ferris_wheel.gd")
const BASE := Vector2(800,781)
const WIDTH := 690.0
const AXLE := BASE-Vector2(0,348)*WIDTH/576.0
const ROSE := Color("ff99b5")
const BLUE := Color("9cfff3")

func animate() -> void:
	if time>=5.99 and time<11.96:
		_cabin()
		return
	var angle := Wheel.angle(time)
	if time<2.45:
		# 星星通电时灯带从头顶开始，顺时针绕过所有吊舱。
		camera(AXLE+Vector2(0,-4),3.40-1.35*smoothstep(0.2,2.8,time))
	elif time<5.99:
		var follow := Vector2.UP.rotated(angle+3*TAU/8.0)*Wheel.RADIUS*WIDTH/576.0
		var track := smoothstep(4.2,6.5,time)
		camera(MID.lerp(AXLE+follow+Vector2(0,90),track),1+1.34*track)
	else:
		camera(MID,1.14-0.14*smoothstep(11.96,14.0,time))
	background("park",Color("6c7997").lerp(Color.WHITE,smoothstep(0.05,2.48,time)))
	for i in 55:
		var p := Vector2(266+fposmod(i*419.2,1094),21+fposmod(i*129.4,401))
		star(p,1.8+i%4,Color.WHITE,0.36+0.34*sin(time*3.1+i))
	_fireworks(Vector2(395,260),time-2.75,SUN,147)
	_fireworks(Vector2(1223,180),time-3.75,BLUE,154)
	_fireworks(Vector2(334,188),time-11.72,ROSE,158)
	_fireworks(Vector2(1249,260),time-12.13,SUN,179)
	_fireworks(Vector2(537,130),time-12.51,BLUE,134)
	shadow(BASE,700)
	glow(AXLE,507,PEACH,0.33*smoothstep(0.12,2.45,time))
	props.wheel.draw(self,art,BASE,WIDTH,time,Color("ad95a6").lerp(Color.WHITE,smoothstep(0.05,1.45,time)),plate("cabin"))
	for i in 8:
		var d := Vector2.UP.rotated(angle+i*TAU/8)
		for j in 6:
			var p := AXLE+d*(101+j*29)
			var strength := smoothstep(0.12,0.35,time-j*0.10-i*0.07)
			star(p,4.8,SUN,strength*(0.85+0.15*sin(time*4+j)))
	for i in 48:
		var bulb := AXLE+Vector2.UP.rotated(angle+i*TAU/48)*257*WIDTH/576.0
		glow(bulb,31,Wheel.COLORS[(i/3)%4],0.6*smoothstep(0.06,0.24,time-i/42.0))
	glow(AXLE,127,SUN,0.3+0.2*cos(time*3))
	glint(AXLE,92,time-0.59,Color.WHITE)
	for side in [-1,1]:
		art.sprite(self,"market",3,Vector2(800+side*495,765),148)
		art.sprite(self,"decor",4,Vector2(800+side*352,816),327)
		glow(Vector2(800+side*471,577),72,PEACH,0.43)
	art.sprite(self,"decor",4,Vector2(40,985),440)
	art.sprite(self,"decor",4,Vector2(1560,985),440)
	sprite(Vector2(458+97*sin(time),363+66*sin(time*1.52)),103)
	petals(33,135,8)
	flash(time-2.45)

func _cabin() -> void:
	# 近景单独使用高空俯视的河谷，吊舱从吊环受力，保持竖直。
	var t := time-6
	var u := t/6
	draw_texture_rect(plate("aerial"),Rect2(-204+146*u,-193+182*u,1990,1120),false)
	_fireworks(Vector2(348,350),t-2.7,SUN,190)
	_fireworks(Vector2(175,163),t-3.75,ROSE,143)
	for i in 20:
		var v := 0.45+0.04*(i%10)
		var p := Vector2(44+fposmod(i*379.1,1282)+26*sin(i+t*1.05),900-fposmod(i*411+94*t*v,1020))
		glow(p,53*v,PEACH,0.57)
		prop("lantern",p,47*v,0.16*sin(t*1.52+i))
	var pivot := Vector2(1077-125*u,7-112*sin(u*PI))
	var side := 917.0
	draw_line(pivot-Vector2(7,165),pivot+Vector2(0,55),Color("71342a"),31,true)
	draw_line(pivot-Vector2(9,165),pivot+Vector2(-3,55),Color("ffbd4e"),18,true)
	draw_set_transform(pivot,0.035*sin(t*2.15))
	draw_texture_rect(plate("cabin"),Rect2(-side*0.5,0,side,side),false)
	for x in [-0.29,0.29]:
		glow(Vector2(x,0.41)*side,115,Color("ffd123"),0.27+0.11*sin(time*4))
	var angle := 0.035*sin(t*2.15)
	var ratio := side/1254.0
	draw_set_transform(pivot-Vector2(side*0.5,0).rotated(angle),angle,Vector2.ONE*ratio)
	_faces(t)
	draw_set_transform(Vector2.ZERO)
	# 近处的一盏天灯掠过镜头。远处灯群升得慢，近处窜得快。
	var near := Vector2(52+63*t,1085-t*251)
	glow(near,178,PEACH,0.63)
	prop("lantern",near,137,-0.06+0.09*cos(t*2.1))
	if t>3.64:
		var right := Vector2(1610-50*(t-3.64),1100-(t-3.64)*398)
		glow(right,260,PEACH,0.55)
		prop("lantern",right,245,-0.07*sin(2.5*t))

func _faces(t: float) -> void:
	# 逐帧画眼睑和嘴形，停顿时合口。眼睛的高光追随左边升起的天灯。
	var skin := Color("ffd0a1")
	var ink := Color("431e1d")
	var is_sister := absf(t-1.44)<0.075 or absf(t-4.27)<0.075
	var is_little := absf(t-0.38)<0.075 or absf(t-2.65)<0.072 or absf(t-5.63)<0.086
	for i in 4:
		var p: Vector2=[Vector2(410,626),Vector2(496,606),Vector2(766,706),Vector2(853,693)][i]
		if (i<2 and is_sister) or (i>=2 and is_little):
			var r: float=[19.0,28.0,22.0,30.0][i]
			var edge := 3.29 if i%2==0 else 2.97
			var cover := p-Vector2(0,1.8)
			draw_circle(cover,r+2.4,skin,true,-1,true)
			glow(cover,r*1.68,skin,0.81)
			glow(cover+Vector2(0,r*0.92),r,Color("f3906c"),0.46)
			draw_arc(p+Vector2(0,r*0.81),r,edge+0.73,edge+2.36,26,ink,5.8,true)
		else:
			var sparkle := p+Vector2(-5,-11)
			star(sparkle,3.6+sin(5.0*t+i),Color.WHITE,0.7)
	# 妹妹分两句说话，第二句接在姐姐眨眼之后。
	var open := 0.0
	for beat in [0.88,1.56,1.92,3.02,3.39,3.73,4.03,4.38,4.69,5.03]:
		open=maxf(open,1.0-smoothstep(0.035,0.21,absf(t-beat)))
	if t<0.23 or t>5.25:
		open=1
	if open<0.95:
		var p := Vector2(815,747)
		draw_circle(p,31,skin,true,-1,true)
		glow(p,46,skin,0.68)
		if open<0.21:
			draw_arc(p-Vector2(0,18),22,0.70,2.29,28,Color("a5442b"),2.7,true)
		else:
			var r := 11+open*13
			draw_circle(p,r,Color("781c17"),true,-1,true)
			draw_circle(p+Vector2(0,r*0.26),r*0.68,Color("ff866a"),true,-1,true)
			draw_arc(p,r*0.81,4.07,5.30,19,Color("fff7ed"),3,true)

func _fireworks(at: Vector2, t: float, color: Color, r: float) -> void:
	if t< -0.68 or t>2.1:
		return
	if t<0:
		var p := at+Vector2(-t*54,t*t*880)
		draw_line(p,p+Vector2(5,42),Color(SUN,0.69),3.8,true)
		star(p,12.0,SUN)
		return
	glow(at,r*1.3,color,0.68*exp(-t*3))
	var fade := 1.0-smoothstep(0.69,2.1,t)
	for i in 42:
		var d := Vector2.UP.rotated(i*TAU/42.0+0.21)*(r*(1-0.34*(i%2)))
		var tip := at+d*(1-exp(-t*2.9))+Vector2(0,69*t*t)
		var past := maxf(0,t-0.16)
		var tail := at+d*(1-exp(-past*2.9))+Vector2(0,69*past*past)
		draw_line(tail,tip,Color(color,0.6*fade),3,true)
		star(tip,7.1-2.6*t,color,fade)

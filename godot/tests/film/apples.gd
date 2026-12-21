extends "res://tests/film/stage.gd"

const FRUIT := Vector2(623,396)
const SERVE := [Vector2(421,564),Vector2(638,570),Vector2(1035,493),Vector2(1242,460)]

func animate() -> void:
	if time>=5.6 and time<8.0:
		_table()
	elif time<5.6:
		_arrival()
	else:
		_feast()
	petals(34,94,8.7,Color("ffe7bf"))
	flash(time-5.6,SUN,0.72)

func _cart(at: Vector2, distance: float) -> void:
	shadow(at,470)
	art.sprite(self,"market",2,at,412)
	for x in [-0.279,0.193]:
		wheel("market",2,at,412,Vector2(x,-0.176),0.17,distance)

func _garden() -> void:
	background("orchard")
	art.sprite(self,"market",0,Vector2(1132,568),362)
	art.sprite(self,"decor",4,Vector2(1580,830),483)
	art.sprite(self,"decor",4,Vector2(42,864),454)
	flock(time-0.1,Vector2(315,161),Vector2(166,6),6,15)

func _arrival() -> void:
	var t := minf(2.45,time)
	var distance := 465*(1-pow(1-t/2.45,1.55))
	var cart := Vector2(224+distance,661+1.7*sin(distance*0.16))
	var travel := distance if t<2.45 else -1.0
	if time<1.4:
		camera(cart-Vector2(0,135),1.91-0.39*time)
	elif time<3.5:
		camera(Vector2(718,468),1.14-0.06*(time-1.4))
	else:
		camera(Vector2(950,415),1.27+0.21*smoothstep(3.5,5.6,time))
	_garden()
	var keeper := Vector2(1225,695)
	shadow(keeper,240)
	Art.figure(self,0,keeper,373)
	person(1,Vector2(cart.x+246,685),339,Vector2.RIGHT if t<2.45 else Vector2(1,1),travel)
	_cart(cart,distance)
	for i in 2:
		var x := cart.x-247-i*157
		person(3 if i==0 else 0,Vector2(x,731-i*22),233+i*48,Vector2.RIGHT if t<2.45 else Vector2(1,1),
			travel,hop(time-2.37-i*0.18,44))
	var fairy := Vector2(cart.x+176+87*sin(time*1.8),294+39*cos(time*3))
	sprite(fairy,129)
	if time>=2.54:
		var u := smoothstep(2.54,3.49,time)
		var v := clampf((time-4.54)/1.21,0,1)
		var pos := FRUIT.lerp(Vector2(1101,489),u)-Vector2(0,192*4*u*(1-u))
		pos=pos.lerp(Vector2(909,514),v)-Vector2(0,128*4*v*(1-v))
		var size := 86+459*pow(v,2.7)
		glow(pos,size*1.17,Color("ffbc65"),0.7)
		prop("apple",pos,size,0.48*sin(u*TAU)+0.31*v)
		glint(pos+Vector2(-0.23,-0.23)*size,23,time-3.6,Color.WHITE)
		glint(pos+Vector2(-0.23,-0.23)*size,43,time-5.36,Color.WHITE)

func _table() -> void:
	var t := time-5.6
	camera(Vector2(815,446),1.0+0.095*smoothstep(0,2.6,t))
	draw_texture_rect(plate("orchard"),Rect2(-70+24*t,0,1860,1046),false)
	var s := 1600.0/1672
	draw_set_transform(Vector2(0,21),0,Vector2.ONE*s)
	draw_texture_rect(plate("sharing"),Rect2(0,0,1672,941),false)
	for i in 6:
		var p: Vector2=[Vector2(491,518),Vector2(946,575),Vector2(1334,575),Vector2(1113,876),Vector2(391,828),Vector2(764,355)][i]
		glint(p,15+5*(i%2),t-0.24-0.37*i,Color.WHITE)
	# 听妈妈说“好甜呀”，笑着合一下眼睛。
	if absf(t-1.57)<0.085:
		for p in [Vector2(433,348),Vector2(506,321)]:
			var r := 29.0 if p.x<460 else 15.5
			draw_circle(p,r+2.5,Color("ffce9f"),true,-1,true)
			draw_arc(p+Vector2(2,19),r,3.56,5.09,26,Color("56251b"),5,true)
	draw_set_transform(Vector2.ZERO)
	glow(Vector2(328,56),347,Color("ffbf67"),0.21)

func _feast() -> void:
	var t := time-8
	camera(Vector2(807,502),1.13-0.13*smoothstep(0,4.86,t))
	_garden()
	shadow(Vector2(1369,660),225)
	Art.figure(self,0,Vector2(1369,660),366)
	person(2,Vector2(805,628),381,Vector2.DOWN,-1,0,t<2.7)
	_cart(Vector2(853,763),465)
	person(1,Vector2(1147,693),344,Vector2(-1,1),-1,hop(t-1.84),t>1.5)
	person(0,Vector2(318,712),314,Vector2(1,1),-1,hop(t-0.48),t>0.26)
	person(3,Vector2(534,736),277,Vector2(1,1),-1,hop(t-1.16),t>0.93)
	for i in 4:
		var u := clampf((t+0.1-i*0.68)/0.58,0,1)
		if u==0:
			continue
		var p := Vector2(803,492).lerp(SERVE[i],u)-Vector2(0,170*4*u*(1-u))
		if u>=1:
			p.y-=hop(t-0.48-i*0.68) if i<3 else 0.0
		prop("apple",p,64,0.41*sin(7*u+i))
		glint(p-Vector2(14,21),16,t-0.57-i*0.68)
	sprite(Vector2(726+258*sin(t*1.35),217+48*cos(t*3)),122)
	if t>2.43:
		for i in 32:
			var a := (t-2.44-i*0.014)
			var p := Vector2(803,347)+Vector2(-415+i*27,-100-(i%7)*47)*a+Vector2(0,177*a*a)
			star(p,10.0,Finale.PAPER[i%5],smoothstep(0,0.19,a)*(1-smoothstep(1.23,2.24,a)))

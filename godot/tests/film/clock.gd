extends "res://tests/film/stage.gd"

const DIAL := Vector2(800,321)
const BELL := Vector2(622,104)
const SUNRISE := Vector2(183,346)

func animate() -> void:
	if time<2.42:
		camera(DIAL,3.57-1.12*smoothstep(0.5,2.6,time))
		_tower()
	elif time<6.58:
		_bell()
	elif time<10.96:
		var t := time-6.58
		camera(Vector2(790,424),1.21-0.21*smoothstep(0,4.64,t))
		background("clock")
		glow(SUNRISE,315,Color("ffdd77"),0.64+0.11*sin(t*2.0))
		flock(t+0.82,Vector2(94,378),Vector2(330,-24),19,33)
		var pink := Vector2(597+167*smoothstep(0,1.22,t),775)
		person(1,Vector2(295,749),345,Vector2(0.5,-1))
		person(2,Vector2(446,766),308,Vector2.UP)
		person(0,pink,285,Vector2(1,-1) if t<1.5 else Vector2.UP, pink.x if t<1.22 else -1.0,hop(t-1.54), t>1.71)
		person(3,Vector2(965,783),240,Vector2.UP,-1,hop(t-2.02,61))
		sprite(Vector2(628+t*146,400+39*sin(t*3)),121)
		_echo(Vector2(1297,303),t-1.52,450)
		_echo(Vector2(1297,303),t-2.09,364)
		art.sprite(self,"forest",7,Vector2(100,951),497)
		art.sprite(self,"forest",7,Vector2(1471,951),488)
	else:
		var t := time-10.96
		camera(Vector2(800,464),1.12-0.12*smoothstep(0,2.94,t))
		_tower()
		var x := [720,1114,935,503]
		for i in [1,2,0,3]:
			person(i,Vector2(x[i],790-13*int(i==1 or i==2)),C.HERO_HEIGHT[i]*2.74,Vector2.DOWN,
				-1,hop(t-0.39-i*0.185,54),t>0.49+i*0.185 and t<1.62+i*0.185)
		sprite(Vector2(621+193*t,410-57*sin(3*t)),99)
		flock(t+0.72,Vector2(28,245),Vector2(363,-14),18,26)
		_echo(DIAL,t,570)
		_echo(DIAL,t-0.47,523)
	petals(44,115,9)
	flash(time-2.41,Color("fff6c9"),0.58)
	flash(time-6.58,Color("ffedb9"),0.42)

func _tower() -> void:
	background("clock")
	var wake := smoothstep(0.39,2.22,time)
	var tint := Color("8b82ad").lerp(Color.WHITE,wake)
	shadow(Vector2(800,784),978)
	draw_texture_rect(Finale.CLOCK,Rect2(236,34,1128,752),false,tint)
	draw_circle(DIAL,100,Color("ffdf98")*tint,true,-1,true)
	draw_circle(DIAL,94,Color("ffefbb")*tint,true,-1,true)
	draw_arc(DIAL,87,0,TAU,156,Color("dc9636"),1.8,true)
	for i in 60:
		var d := Vector2.UP.rotated(i*TAU/60.0)
		var major := i%5==0
		draw_line(DIAL+d*(72 if major else 82),DIAL+d*91,Color("93431d"),5 if major else 1.8,true)
	for i in [-1,1]:
		glow(DIAL+Vector2(215*i,-9),71,Color("ffbe48"),0.42*wake)
	var old: float=1.82*(1-smoothstep(0.52,2.18,time))
	var seconds := maxf(0,time-2.18)
	var minute := (seconds/3600-old)*TAU
	var hour := PI+minute/12
	for hand in [[hour,53.0,6.8],[minute,76.0,4.5]]:
		var d := Vector2.UP.rotated(hand[0])
		draw_line(DIAL-d*12,DIAL+d*hand[1],Color("6a2c14"),hand[2]+2,true)
		draw_line(DIAL-d*11,DIAL+d*hand[1],Color("da8c24"),hand[2]-1,true)
		draw_circle(DIAL+d*hand[1],hand[2]*0.76,Color("80360f"),true,-1,true)
	draw_line(DIAL,DIAL+Vector2.UP.rotated((seconds/60.0-0.111*(1-wake))*TAU)*81,Color("b32125"),1.7,true)
	var fit := smoothstep(0.08,0.61,time)
	art.item(self,10,DIAL+Vector2(-34,33)*(1-fit),132-95*fit,5.9*fit-0.68*minute)
	glint(DIAL,57,time-0.63,Color.WHITE)
	if time>1.95:
		glow(DIAL,195,SUN,maxf(0,1-absf(time-2.22)*4))
	art.sprite(self,"decor",4,Vector2(245,793),343)
	art.sprite(self,"decor",4,Vector2(1364,793),356)

func _bell() -> void:
	var t := time-2.42
	camera(Vector2(676,398),1.29-0.29*smoothstep(0,4.17,t))
	background("clock")
	glow(SUNRISE,376,Color("ffcd6c"),0.59)
	flock(t,Vector2(618,380),Vector2(269,-28),17,35)
	# 悬点锁在梁上，两声之间摆过最低点，振幅逐渐衰减。
	var swing := 0.31*cos((time-2.18)*PI/1.735)*exp(-t*0.12)
	var lip := BELL+Vector2(0,454).rotated(swing)
	for n in [2.18,3.93,5.65]:
		_echo(lip,time-n,653)
		glint(lip+Vector2(67,3),44,time-n)
	for strip in [[0,57,"562617"],[6,40,"94291c"],[16,6,"f2ac47"],[45,12,"ffc850"]]:
		draw_rect(Rect2(0,strip[0],1600,strip[1]),Color(strip[2]))
	draw_line(BELL-Vector2(0,99),BELL,Color("53301d"),39,true)
	draw_line(BELL-Vector2(5,89),BELL,Color("cc8532"),21,true)
	prop("bell",BELL,590,swing)
	glint(BELL+Vector2(-136,273).rotated(swing),34,time-3.38,Color.WHITE)
	glint(BELL+Vector2(219,389).rotated(swing),27,time-5.27)
	art.sprite(self,"market",3,Vector2(1425,832),254)
	art.sprite(self,"forest",7,Vector2(164,999),600)

func _echo(at: Vector2, age: float, r: float) -> void:
	if age<0 or age>1.79:
		return
	var strength := smoothstep(0,0.24,age)*(1-smoothstep(0.39,1.77,age))
	var radius := r*(0.12+age*0.51)
	draw_arc(at,radius,0,TAU,172,Color("fffbb0",strength*0.65),5.4,true)
	for j in 16:
		var d := Vector2.UP.rotated(TAU*j/16+age*0.21)
		star(at+d*radius,11.6,SUN,strength)

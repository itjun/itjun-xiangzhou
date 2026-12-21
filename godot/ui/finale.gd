extends RefCounted

const C := preload("res://game/catalog.gd")
const Stories := preload("res://game/stories.gd")
const Art := preload("res://ui/art.gd")
const Actor := preload("res://game/actor.gd")
const FerrisWheel := preload("res://ui/ferris_wheel.gd")
const PLANKS := preload("res://art/terrain/planks.webp")
const WATER := preload("res://art/terrain/water.webp")
const CLOCK := preload("res://art/facades/buildings-1.webp")
const PAPER := [Color("ff5360"),Color("fff09b"),Color("65f6ea"),Color("ffbb3d"),Color("ffa4de")]
const STAR := [Vector2(0,-1),Vector2(0.23,-0.24),Vector2(1,0),Vector2(0.23,0.24),
	Vector2(0,1),Vector2(-0.23,0.24),Vector2(-1,0),Vector2(-0.23,-0.24)]

var wheel := FerrisWheel.new()
var family: Array[Actor] = []
var art: Art
var hero := 0

func _init() -> void:
	for h in C.HEROES:
		family.append(Actor.new(h.id,Vector2.ZERO,1,0,0,100))

# 结局用界面时钟。只操作单独的演员，重播不影响战斗、成绩和存档。
func draw(node: CanvasItem, book: Art, story: int, who: int, t: float) -> void:
	art=book
	hero=who
	match story:
		Stories.APPLES: _orchard(node,t)
		Stories.CLOCK: _clock(node,t)
		Stories.BRIDGE: _bridge(node,t)
		Stories.PARK: _park(node,t)
		Stories.TRAIN: _train(node,t)
	_confetti(node,t)

func _shadow(node: CanvasItem, p: Vector2, width: float) -> void:
	node.draw_set_transform(p,0,Vector2(1,0.22))
	for i in 4:
		node.draw_circle(Vector2.ZERO,width*(0.5-0.05*i),Color("42251523"),true,-1,true)
	node.draw_set_transform(Vector2.ZERO)

func _walk(node: CanvasItem, who: int, p: Vector2, height: float, distance: float, jump := 0.0) -> void:
	var actor := family[who]
	actor.is_walking=distance>=0
	actor.stride=fposmod(distance/(height*0.86),1)
	actor.face=Vector2.RIGHT if actor.is_walking else Vector2.DOWN
	_shadow(node,p,height*0.62-jump*0.4)
	art.person(node,actor,p-Vector2(0,jump),height)

func _jump(t: float) -> float:
	var phase := fposmod(t,4.8)
	return maxf(0,1-pow((phase-0.29)/0.29,2))*37

func star(node: CanvasItem, p: Vector2, radius: float, col: Color) -> void:
	if radius<0.36 or col.a<=0.0:
		return
	if radius<1.0:
		node.draw_circle(p,radius,col)
		return
	var points := PackedVector2Array()
	for q in STAR:
		points.append(p+q*radius)
	node.draw_colored_polygon(points,col)

func _orchard(node: CanvasItem, t: float) -> void:
	node.draw_rect(Rect2(-72,-3,1344,756),Color("402f221f"))
	art.sprite(node,"decor",5,Vector2(953,404),490)
	art.sprite(node,"market",0,Vector2(639,459),302)
	var farmer := Vector2(1081,548)
	_shadow(node,farmer,135)
	Art.figure(node,6,farmer,203)
	var travel := smoothstep(0,2.3,t)
	var foot := Vector2(473+395*travel,534)
	_shadow(node,foot,280)
	art.sprite(node,"market",2,foot,278)
	for x in [-87,52]:
		_rolling(node,foot+Vector2(x,-49),44,(foot.x-473)/44)
	_walk(node,hero,Vector2(652,612),188, -1,_jump(t-2.95))
	Art.companion(node,Vector2(612+18*sin(t),319+11*cos(3*t)),98)
	for i in 3:
		var f := fposmod(t-2.0-0.45*i,5.5)
		if f>1.85:
			continue
		var u := minf(1,f/0.83)
		var target: Vector2=[Vector2(724,419),Vector2(1016,371),Vector2(667,302)][i]
		var p := Vector2(808,340).lerp(target,u)-Vector2(0,156*4*u*(1-u))
		var size := 1-smoothstep(1.42,1.85,f)
		node.draw_set_transform(p,0.32*sin(7*f),Vector2.ONE*size)
		for side in [-1,1]:
			node.draw_circle(Vector2(6*side,0),15,Color("ac2922"),true,-1,true)
			node.draw_circle(Vector2(6*side,-3),14,Color("f94722"),true,-1,true)
		node.draw_circle(Vector2(-10,-8),4,Color("ffeda0"))
		node.draw_line(Vector2(0,-11),Vector2(4,-27),Color("64351a"),4,true)
		node.draw_arc(Vector2(5,-13),9,-1.5,0.5,14,Color("94ca36"),9,true)
		node.draw_set_transform(Vector2.ZERO)
		star(node,p+Vector2(23,-21),11*size,Color("ffffad"))

func _rolling(node: CanvasItem, p: Vector2, r: float, angle: float) -> void:
	node.draw_circle(p,r,Color("65371e"),true,-1,true)
	node.draw_arc(p,r*0.89,0,TAU,40,Color("f2b94a"),r*0.12,true)
	for i in 4:
		var d := Vector2.RIGHT.rotated(angle+i*PI/4)*r*0.78
		node.draw_line(p-d,p+d,Color("d78a37"),r*0.16,true)
	node.draw_circle(p,r*0.32,Color("ffda75"),true,-1,true)
	node.draw_circle(p,r*0.19,Color("99512b"),true,-1,true)

func _clock(node: CanvasItem, t: float) -> void:
	var dial := Vector2(843,221)
	node.draw_rect(Rect2(-72,-3,1344,756),Color("183353",0.48-0.32*smoothstep(1.4,3.5,t)))
	_shadow(node,Vector2(843,489),553)
	node.draw_texture_rect(CLOCK,Rect2(520,60,646,431),false)
	node.draw_circle(dial,57,Color("ffe49d"),true,-1,true)
	for i in 12:
		var d := Vector2.UP.rotated(TAU*i/12.0)
		node.draw_line(dial+d*43,dial+d*53,Color("903f1f"),4,true)
	var turn := smoothstep(0.1,1.7,t)
	var minutes := 2.0*(turn-1)+maxf(0,t-1.7)/60.0
	for hand in [Vector2(minutes/12,31),Vector2(minutes,45)]:
		var tip: Vector2=dial+Vector2.UP.rotated(hand.x*TAU)*hand.y
		node.draw_line(dial,tip,Color("843615"),7,true)
		node.draw_line(dial,tip,Color("e79a2e"),3,true)
	node.draw_circle(dial,7,Color("a44917"),true,-1,true)
	for i in 3:
		var pulse := fposmod(t-1.7-0.59*i,5.7)/1.8
		if pulse<1:
			node.draw_arc(dial,61+pulse*245,0,TAU,144,Color(1,0.91,0.5,0.95*(1-pulse)),6-pulse*4,true)
			for j in 12:
				star(node,dial+Vector2.UP.rotated(j*TAU/12.0)*(61+pulse*245),12,Color(1,1,0.82,1-pulse))
	for side in [-1,1]:
		var light := dial+Vector2(123*side,-4)
		node.draw_circle(light,40,Color(1,0.74,0.23,0.29*turn))
		node.draw_circle(light,17,Color(1,0.92,0.38,(0.28+sin(t*3)*0.15)*turn))
	_walk(node,hero,Vector2(789,617),195,-1,_jump(t-1.7))
	_shadow(node,Vector2(970,591),129)
	Art.figure(node,0,Vector2(970,591),183)
	Art.companion(node,Vector2(648+25*sin(t),407+12*cos(t*3)),104)

func _bridge(node: CanvasItem, t: float) -> void:
	node.draw_rect(Rect2(-72,-3,1344,756),Color("10344928"))
	node.draw_texture_rect(WATER,Rect2(326,323,950,440),false)
	for i in 69:
		var p := Vector2(466+fposmod(i*67.0-t*59,822),337+fposmod(i*47.0+t*16,423))
		var brightness := 0.54+0.39*sin(3*t+i)
		node.draw_line(p,p+Vector2(23+12*sin(t+i),2),Color(0.9,1,1,brightness),2,true)
	for i in 6:
		art.sprite(node,"rail",3,Vector2(439+154*i,344),158)
		art.sprite(node,"rail",4,Vector2(439+154*i,431),162)
		node.draw_texture_rect(PLANKS,Rect2(362+i*154,424,155,153),false,Color("e4d4bc"))
		node.draw_rect(Rect2(362+i*154,576,155,22),Color("703617"))
		node.draw_rect(Rect2(362+i*154,576,155,5),Color("d78541"))
	var travelled := 212*t
	for i in 4:
		var x := minf(1105-i*144,532-i*170+travelled)
		var who := (hero+i)%4
		var walk := travelled if x<1105-i*144 else -1.0
		_walk(node,who,Vector2(x,500+14*(i%2)),C.HERO_HEIGHT[who]*1.82,walk,_jump(t-3.6-0.16*i))
	var villager := Vector2(minf(539,13+travelled*0.72),516)
	if villager.x<539:
		villager.y-=6*absf(sin(t*10))
	_shadow(node,villager,106)
	Art.figure(node,6,villager-Vector2(0,_jump(t-4.2)),161)
	Art.companion(node,Vector2(789+314*sin(t*0.68),276+21*cos(t*2)),108)
	for i in 6:
		var p := Vector2(426+155*i,591)
		art.sprite(node,"market",6,p,161)
		art.sprite(node,"decor",4,p+Vector2(0,38),139)
	for side in [-1,1]:
		art.sprite(node,"market",3,Vector2(833+side*367,452),126)

func _park(node: CanvasItem, t: float) -> void:
	node.draw_rect(Rect2(-72,-3,1344,756),Color("082854",0.43+0.19*smoothstep(0,1.6,t)))
	_shadow(node,Vector2(847,563),452)
	wheel.draw(node,art,Vector2(847,572),516,t)
	for side in [-1,1]:
		art.sprite(node,"decor",4,Vector2(847+side*195,599),215)
	_walk(node,hero,Vector2(675,650),148,-1,_jump(t-1.4))
	Art.companion(node,Vector2(1005+24*sin(t),553+12*sin(3*t)),109)
	for side in [-1,1]:
		var age := fposmod(t-1.2-(0.83 if side==1 else 0.0),4.9)
		if age>1.6:
			continue
		var origin := Vector2(851+side*307,145 if side==1 else 214)
		for i in 20:
			var d := Vector2.UP.rotated(TAU*i/20)
			var p := origin+d*(1-exp(-2.6*age))*(72+35*(i%2))+Vector2(0,42*age*age)
			var color: Color=PAPER[i%5]
			star(node,p,8.5-4*age,Color(color,1-smoothstep(0.6,1.6,age)))

func _train(node: CanvasItem, t: float) -> void:
	# 车头和两节车厢依次出站，车轮按行进距离旋转，后面是全家挥手的插画。
	var cycle := fposmod(t,12.0)
	# 再次入画时，车头从结算牌后方出现。
	var start := 648.0 if t<12 else 284.0
	var front := start+88*cycle+18*cycle*cycle
	var y := 664.0
	node.draw_rect(Rect2(360,y-3,936,15),Color("61321c"))
	node.draw_rect(Rect2(360,y-3,936,5),Color("ffce6a"))
	for i in 3:
		var p := Vector2(front-328*i,y)
		if p.x<141 or p.x>1464:
			continue
		art.sprite(node,"rail",0 if i==0 else 1,p,324)
		if i==0:
			for x in [-47,4,51]:
				_rolling(node,p+Vector2(x,-26),26,front/26.0)
			var bolt := Vector2.RIGHT.rotated(front/26.0)*14
			node.draw_line(p+Vector2(-47,-26)+bolt,p+Vector2(51,-26)+bolt,Color("fae6b2"),6,true)
		else:
			for x in [-110,-65,63,107]:
				_rolling(node,p+Vector2(x,-18),17,front/17.0)
	for j in 13:
		var age := fposmod(t+j*0.117,1.52)
		var steam := Vector2(front+99-age*(91+34*cycle),y-159-age*96)
		node.draw_circle(steam,8+age*18,Color(1,0.97,0.91,0.62-0.4*age),true,-1,true)

func _confetti(node: CanvasItem, t: float) -> void:
	for i in 67:
		var age := fposmod(t-1.3-i*0.037,8.0)
		if age>3.8:
			continue
		var p := Vector2(483+fposmod(i*223.0,774)+24*sin(age*4+i),-27+age*(158+15*(i%7))+17*age*age)
		var col: Color=PAPER[i%5]
		node.draw_set_transform(p,i+age*3.4)
		node.draw_rect(Rect2(-5,-3,11,2+6*absf(sin(age*5+i))),col)
	node.draw_set_transform(Vector2.ZERO)

extends "res://game/terrain.gd"

const C := preload("res://game/catalog.gd")
const RAIL_Y := 942.0 * C.SCALE.y
const TERRACES := [[37,278,330],[368,210,993],[372,593,1000],[1120,215,1492],[1138,629,1492]]
const FIELDS := [
	[34,55,293,226,10],[43,644,252,835,1],[133,449,182,542,11],
	[58,839,164,882,11],[1136,48,1486,259,2],[1195,738,1485,844,3],
	[559,66,950,165,3],[152,400,343,514,3]]
const DOOR_OFFSETS := [1,1,1,-1,-1,1,-1,1,1,1,1,1,-1,1,-1,1,-1,-1]
var roofs: Array[Rect2] = []
var decorations := 0
var wild_plants := 0

func visible_ground(p: Vector2) -> bool:
	if not p.is_finite() or not free_at(p):
		return false
	for roof in roofs:
		if roof.has_point(p):
			return false
	return true

func ground(p: Vector2) -> Vector2:
	var foot := safe(p)
	if visible_ground(foot):
		return foot
	for ring in range(1,18):
		for direction in 12:
			foot=safe(p+Vector2.DOWN.rotated(direction*TAU/12)*ring*48)
			if visible_ground(foot):
				return foot
	return Vector2.INF

func _roof(center: Vector2, width: float) -> void:
	roofs.append(Rect2(center-Vector2(width*0.52,width),Vector2(width*1.04,width+12)))

var back_doors: Array[Vector2] = []
var road: Image
var rng := RandomNumberGenerator.new()
var devices := {}
var movable := {}
var streets: Array[Vector2] = []
var stairs: Array[Vector2] = []
var crates: Array[Vector2] = []

func _init() -> void:
	rng.seed = 414031
	start(C.SIZE,Vector2(48,30))
	# 无窗口驱动会返回贴图缓存里的同一张图。导航只缩小自己的副本。
	road = load("res://art/terrain/roads.png").get_image().duplicate()
	if road.is_compressed():
		road.decompress()
	_water_and_rail()
	_houses()
	_landmarks()
	_terraces()
	_neighborhoods()
	_plant()
	# 导航偏爱铺好的路，允许从草地抄近路。
	road.resize(nav.region.size.x,nav.region.size.y,Image.INTERPOLATE_BILINEAR)
	for y in nav.region.size.y:
		for x in nav.region.size.x:
			var pixel := road.get_pixel(x,y)
			if pixel.r+pixel.g<0.38:
				nav.set_point_weight_scale(Vector2i(x,y),1.38)
	road = null

func reset_gates(run) -> void:
	set_gate("cart",Rect2(movable.cart-Vector2(90,58),Vector2(180,58)),not run.is_cart_moved)
	set_gate("latch",Rect2(movable.latch-Vector2(73,23),Vector2(146,26)),not run.is_latch_open)
	set_gate("garden",Rect2(movable.garden-Vector2(70,46),Vector2(140,45)),not run.supplies.has(2))


func _water_and_rail() -> void:
	# 每一行的可走宽度与屏幕上的桥面一致。两侧护栏保留缺口给桥头。
	for j in range(1024):
		var cx := C.river_x(j+0.5)
		var half := C.river_half(j+0.5)
		var is_bridge := false
		for bridge in C.BRIDGES:
			if absf(j+0.5-bridge[1]) <= bridge[3]*0.5:
				is_bridge = true
				break
		if not is_bridge:
			obstacle(Rect2(C.world(cx-half,j),C.world(half*2,1)))
	for b in C.BRIDGES:
		var center := C.world(b[0],b[1])
		var extent := C.world(b[2],b[3])/2.0
		var wood: bool = b[1] in [393,521]
		var count := ceili(extent.x*2.0/(128.0 if wood else 174.0))
		var width := extent.x*2.0/count
		for side in [-1,1]:
			for dx in count:
				var p := center+Vector2((dx+0.5)*width-extent.x,side*extent.y+7)
				var fence := prop("moving" if wood else "rail",5,p,width+4.0,Vector2(width+1,16))
				var row := 0 if side<0 else 1
				if dx<3-row:
					fence.repair_bridge=C.BRIDGES.find(b)
					fence.repair_row=row
					fence.plank=dx
			for dx in [-1,1]:
				prop("street",8,center+Vector2((extent.x+30)*dx,extent.y*side),49,Vector2(22,18))
	obstacle(Rect2(0,RAIL_Y-28,C.SIZE.x,C.SIZE.y-RAIL_Y+28))
	var train := C.world(755,943)
	for i in range(4):
		prop("rail",1,train-Vector2((i+1)*389,0),395)
	prop("rail",0,train,425)
	for j in range(30,1518,11):
		prop("forest",6,C.world(j,968+rng.randf_range(0,12)),380)

func _houses() -> void:
	for i in C.HOUSES.size():
		var row: Array = C.HOUSES[i]
		var door := C.door(i)
		var width: float = row[5]
		var center := door-Vector2((row[4]-0.5)*width,44)
		var frame := i if i<12 else i-12
		var sheet := "homes" if i<12 else "shops"
		if i==17:
			sheet="buildings"
			frame=3
		var footprint := Vector2(width*0.89,width*0.47)
		prop(sheet,frame,center,width,footprint)
		_roof(center,width)
		var side: int = DOOR_OFFSETS[i]
		var exit := center+Vector2(side*(footprint.x*0.5+56),-footprint.y*0.76)
		back_doors.append(exit)
		for sign_dir in [-1,1]:
			prop("forest",9,center+Vector2(sign_dir*width*0.36,38),82,Vector2.ZERO,true,false)
		prop("street",8,center+Vector2(-side*width*0.54,85 if i==17 else 15),51,Vector2(24,20))

func _landmarks() -> void:
	var p := C.zone(0)
	prop("major",0,p+Vector2(0,-100),376,Vector2(323,142))
	for dir in [-1,1]:
		for j in range(3):
			prop("street",(j+int(dir>0))%2,p+Vector2(dir*(436+38*j),-154+226*j),192,Vector2(157,74))
			prop("decor",8,p+Vector2(dir*(544+26*j),-132+226*j),114,Vector2(89,65))
		prop("street",3,p+Vector2(dir*324,352),147,Vector2(132,64))
		prop("moving",7,p+Vector2(dir*529,561),304,Vector2(239,137))
		prop("buildings",0,p+Vector2(475*dir,-245),542,Vector2(456,158))
		prop("decor",4,p+Vector2(dir*383,330),209,Vector2.ZERO,true,false)
		prop("decor",2,p+Vector2(dir*196,-80),125,Vector2(100,34))
		prop("decor",1,p+Vector2(587*dir,83),296,Vector2.ZERO,true,false)
		prop("street",8,p+Vector2(dir*245,-110),56,Vector2(22,20))
	p = C.orchard_start()
	for q in [Vector2(-506,-86),Vector2(-335,-218),Vector2(523,121),Vector2(-353,328),Vector2(-572,405),Vector2(494,351)]:
		prop("decor",5,p+q,297,Vector2(85,47))
		prop("decor",1,p+q+Vector2(0,17),282,Vector2.ZERO,true,false)
	prop("decor",8,p+Vector2(149,-102),106,Vector2(89,39))
	prop("decor",4,p+Vector2(360,332),283,Vector2(189,34))
	prop("decor",1,p+Vector2(-358,162),329,Vector2.ZERO,true,false)
	for j in range(4):
		prop("rail",4,p+Vector2(-420+j*145,335),150,Vector2(142,22))
		prop("forest",11,p+Vector2(420+j*105,-265),120,Vector2.ZERO,true,false)
	prop("street",3,p+Vector2(-370,103),140,Vector2(124,61))
	prop("street",11,p+Vector2(181,-37),75,Vector2(32,23))
	movable["latch"]=p+Vector2(160,335)
	prop("rail",4,p+Vector2(305,335),150,Vector2(142,22))
	p=C.zone(1)
	for dir in [-1,1]:
		for j in range(3):
			prop("decor",5,p+Vector2(dir*(403+j*44),-190+j*245),275,Vector2(76,41))
		prop("forest",5,p+Vector2(dir*290,-122),179,Vector2(171,47))
	prop("street",3,p+Vector2(-195,140),146,Vector2(115,60))
	prop("decor",4,p+Vector2(295,176),203,Vector2(150,34))
	p = C.zone(2)
	prop("major",0,p+Vector2(-301,52),302,Vector2(215,101))
	prop("shops",9,p+Vector2(109,-180),547,Vector2(463,173))
	for j in [-1,1]:
		prop("decor",4,p+Vector2(j*247,-111),233,Vector2(171,40))
		prop("forest",3,p+Vector2(j*451,-167),330,Vector2(97,43))
	for j in range(-3,4):
		if j != 0:
			prop("forest",5,p+Vector2(j*175,308),179,Vector2(171,47))
			prop("forest",9,p+Vector2(j*175,346),100,Vector2.ZERO,true,false)
		if absi(j)!=1:
			prop("forest",5,p+Vector2(310,j*105),143,Vector2(137,54))
	movable["garden"]=p+Vector2(310,105)
	p = C.zone(3)
	prop("major",7,p+Vector2(0,-106),524,Vector2.ZERO,false,false)
	prop("shops",7,p+Vector2(-495,13),408,Vector2(315,130))
	prop("decor",8,p+Vector2(-306,-21),94,Vector2(75,37))
	prop("forest",0,p+Vector2(479,-17),321,Vector2(73,53))
	for dir in [-1,1]:
		obstacle(Rect2(p+Vector2(dir*187-78,-215),Vector2(156,106)))
		for k in range(5):
			prop("forest",15,p+Vector2(dir*(317+k*116),-106),120,Vector2(118,63))
		prop("street",7,p+Vector2(dir*260,144),114,Vector2(101,28))
	movable["cart"] = p+Vector2(0,-61)
	p = C.zone(4)
	prop("moving",0,p+Vector2(-342,-86),411,Vector2(268,139))
	prop("moving",0,p+Vector2(326,-114),385,Vector2(255,132))
	for j in range(10):
		prop("decor",3,p+Vector2(-645+144*j,-257),180,Vector2.ZERO,true,false)
	for dir in [-1,1]:
		for j in range(5):
			var x := 565-rng.randf_range(-20,30)
			if dir<0 or j>=3:
				prop("decor",3,p+Vector2(dir*x,107*j-93),159)
		prop("decor",1,p+Vector2(dir*267,220),246,Vector2.ZERO,true,false)
	prop("shops",10,p+Vector2(590,105),408,Vector2(310,128))
	prop("street",3,p+Vector2(-352,278),136,Vector2(127,53))
	for j in range(3):
		movable["hay"+str(j)] = p+Vector2(-270+j*270,205)
	p = C.zone(5)
	prop("buildings",1,p+Vector2(0,-146),585,Vector2(460,165))
	prop("decor",0,p+Vector2(0,197),393,Vector2.ZERO,true,false)
	for j in [-3,-2,2,3]:
		prop("rail",5,p+Vector2(148*j,271),157,Vector2(145,31))
		prop("decor",4,p+Vector2(148*j,314),166,Vector2.ZERO,true,false)
	for dir in [-1,1]:
		prop("moving",8,p+Vector2(dir*436,90),180,Vector2(151,50))
		prop("moving",4,p+Vector2(dir*403,-113),191,Vector2.ZERO,true,false)
		prop("forest",3,p+Vector2(dir*395,-211),271,Vector2(81,42))
		prop("street",8,p+Vector2(dir*337,188),57,Vector2(26,20))
	devices["bell"] = p+Vector2(0,88)
	prop("street",13,devices.bell+Vector2(0,32),101,Vector2.ZERO,true,false)
	p = C.zone(6)
	prop("major",6,p+Vector2(0,-220),411,Vector2(346,74))
	prop("moving",6,p+Vector2(-456,-109),237,Vector2(155,83))
	for dir in [-1,1]:
		prop("decor",7,p+Vector2(dir*465,279),180,Vector2(119,55))
		prop("decor",6,p+Vector2(dir*359,-201),273,Vector2(215,49))
		prop("forest",6,p+Vector2(dir*560,-101),334,Vector2(171,76))
	for j in C.RUINS.size():
		prop("forest",14,p+C.RUINS[j]-Vector2(0,23),82,Vector2(62,53))
	for off in [Vector2(-276,-60),Vector2(220,42),Vector2(-70,243),Vector2(376,-189)]:
		prop("forest",13,p+off,88,Vector2(66,44))
	p = C.zone(7)
	prop("buildings",2,p+Vector2(-280,-91),528,Vector2(434,132))
	prop("decor",8,p+Vector2(-470,40),153,Vector2(124,63))
	prop("moving",3,p+Vector2(316,-141),335,Vector2(269,91))
	for dir in [-1,1]:
		var channel := Rect2(p+Vector2(-879 if dir<0 else 116,256),Vector2(763,131))
		channels[channel]=true
		obstacle(channel)
		prop("decor",6,p+Vector2(dir*470,430),285,Vector2(228,51))
	for q in [Vector2(-464,237),Vector2(362,157),Vector2(518,157)]:
		prop("street",6,p+q,150,Vector2(127,65))
	devices["valve"] = p+Vector2(-218,74)
	prop("street",14,devices.valve,89,Vector2(49,27))
	p = C.zone(8)
	for dir in [-1,1]:
		prop("street",3,p+Vector2(dir*303,228),173,Vector2(143,67))
		prop("street",5,p+Vector2(dir*422,-211),147,Vector2(120,55))
	prop("street",3,C.world(1067,530),158,Vector2(143,56))
	prop("moving",7,p+Vector2(-390,-226),386,Vector2(270,111))
	p = C.zone(9)
	prop("major",4,p+Vector2(82,-108),406,Vector2(310,95))
	prop("decor",2,p+Vector2(40,-91),292,Vector2(219,47))
	prop("street",0,p+Vector2(-536,106),166,Vector2(147,75))
	prop("decor",8,p+Vector2(465,248),161,Vector2(121,48))
	prop("major",5,p+Vector2(388,116),289,Vector2(246,124))
	prop("major",8,p+Vector2(-411,-22),278,Vector2(254,125))
	prop("rail",8,p+Vector2(-528,287),193,Vector2(163,79))
	p = C.zone(10)
	for dir in [-1,1]:
		prop("street",3,p+Vector2(dir*349,21),187,Vector2(169,60))
		prop("street",10,p+Vector2(dir*229,-173),156,Vector2(139,50))
		prop("buildings",0,p+Vector2(dir*371,-228),531,Vector2(445,117))
		prop("decor",6,p+Vector2(dir*448,324),288,Vector2(226,62))
	p = C.zone(11)
	for dir in [-1,1]:
		prop("rail",2,p+Vector2(dir*292,263),127,Vector2(106,65))
		prop("decor",2,p+Vector2(dir*462,246),213,Vector2(174,56))
	prop("rail",1,p+Vector2(546,-232),422,Vector2(383,107))
	prop("rail",0,p+Vector2(243,-232),290,Vector2(238,107))
	for dir in [-1,1]:
		prop("moving",8,p+Vector2(dir*390,-175),167,Vector2(142,42))
	for id in [4,5,7,9]:
		var anchor := C.zone(id)+Vector2(143,8)
		devices[id] = anchor
		prop("street",15,anchor-Vector2(0,27),75,Vector2(67,37))

func _on_road(p: Vector2, clearance := 0.05) -> bool:
	var uv := p / C.SCALE * 3
	var sample := road.get_pixel(clampi(int(uv.x),0,road.get_width()-1),clampi(int(uv.y),0,road.get_height()-1))
	return sample.r+sample.g > clearance or sample.b>0.21

func _terraces() -> void:
	# 崖面遇到路口就向两侧收，台阶铺在缺口上。
	for row in TERRACES:
		var x: int = row[0]
		var y := float(row[1])
		var right: int = row[2]
		var pos := C.world(x,y)
		while pos.x < right*C.SCALE.x:
			pos.y = y*C.SCALE.y+sin(pos.x*0.0025)*47
			var area := Rect2(pos-Vector2(100,168),Vector2(200,193))
			if clear_box(area):
				if _on_road(pos,0.68):
					# 只有真正横跨高差的路才铺台阶。沿崖行走时保持平路。
					var across := _on_road(pos+Vector2(0,144),0.6) and _on_road(pos-Vector2(0,144),0.6)
					var along := _on_road(pos+Vector2(214,0)) and _on_road(pos-Vector2(214,0))
					if across and not along and (stairs.is_empty() or stairs[-1].distance_to(pos)>345):
						stairs.append(pos)
						prop("rail",6,pos,189,Vector2.ZERO,true,false)
				elif int(pos.x/179)%7>1 and not _on_road(pos-Vector2(90,0)) and not _on_road(pos+Vector2(90,0)):
					prop("rail",7,pos,196,Vector2(178,104))
			pos.x+=179

func near_steps(p: Vector2) -> bool:
	for step in stairs:
		if step.distance_to(p)<230:
			return true
	return false

func _spare(point: Vector2, size: Vector2) -> bool:
	var box := Rect2(point-size/2,size).grow(71)
	for exit in back_doors:
		if box.has_point(exit):
			return false
	for j in C.ZONES.size():
		if box.grow(322).has_point(C.zone(j)):
			return false
	if point.y > RAIL_Y-180 or near_steps(point):
		return false
	for dir in [Vector2.ZERO,Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		if _on_road(point+dir*(size*0.5+Vector2(52,35))):
			return false
	return clear_box(Rect2(point-size/2,size))

func _neighborhoods() -> void:
	# 住宅沿街布置，留出贯通宅后的狭巷。
	for band in [[242,308,984,718],[361,699,942,892],[423,85,963,301],[1171,310,1492,590],[44,338,319,665]]:
		for k in range(78):
			var p := C.world(rng.randf_range(band[0],band[2]),rng.randf_range(band[1],band[3]))
			var w := rng.randf_range(390,478)
			if not _spare(p,Vector2(w+250,410)):
				continue
			if not (_on_road(p+Vector2(0,273)) or _on_road(p+Vector2(348,0)) or _on_road(p-Vector2(348,0))):
				continue
			_roof(p,w)
			decorations+=1
			var house := rng.randi_range(6,11)
			prop("moving" if house==8 else "shops",7 if house==8 else house,p,w,Vector2(w*0.89,154))
			prop("street",10,p+Vector2(w*0.24,26),84,Vector2.ZERO,true,false)
			if k%3==0:
				prop("street",8,p-Vector2(w*0.46,-37),51,Vector2(23,18))
	for k in range(1300):
		var p := C.world(rng.randf_range(34,1502),rng.randf_range(50,920))
		if not _on_road(p+Vector2(0,156)) or not _spare(p,Vector2(153,110)):
			continue
		var id: int = [2,4,5,8,9,10,11][rng.randi_range(0,6)]
		var w: float = 54 if id==8 else rng.randf_range(79,137)
		if id==4:
			if clear_box(Rect2(p-Vector2(75,105),Vector2(150,147))) and not near_steps(p):
				crates.append(p)
			continue
		prop("street",id,p,w,Vector2(w*0.76,34))
		streets.append(p)

func _plant() -> void:
	# 四周的林带和铁路是边界。路边远近两层植被颜色稍有差别。
	for x in range(0,int(C.SIZE.x),225):
		if absf(x/C.SCALE.x-C.river_x(9))>33:
			prop("forest",6,Vector2(x,175),332)
	for x in [65,C.SIZE.x-65]:
		for y in range(0,int(RAIL_Y),137):
			prop("forest",6,Vector2(x,y),348)
	obstacle(Rect2(0,0,C.SIZE.x,138))
	obstacle(Rect2(0,0,119,C.SIZE.y))
	obstacle(Rect2(C.SIZE.x-119,0,119,C.SIZE.y))
	for field in FIELDS:
		var frame: int = field[4]
		var step := 144 if frame>=10 else 230
		for x in range(field[0]*int(C.SCALE.x),field[2]*int(C.SCALE.x),step):
			for y in range(field[1]*int(C.SCALE.y),field[3]*int(C.SCALE.y),int(step*0.69)):
				var p := Vector2(x,y)+Vector2(rng.randf_range(-18,18),rng.randf_range(-16,16))
				if not _spare(p,Vector2(143,111)):
					continue
				if frame>=10:
					prop("forest",frame,p,171,Vector2.ZERO,true,false)
				elif rng.randf()>0.23:
					prop("forest",frame,p,rng.randf_range(176,268),Vector2(65,38))
	for k in range(5000):
		var p := Vector2(rng.randf_range(70,C.SIZE.x-70),rng.randf_range(115,RAIL_Y))
		if _on_road(p) or not clear_box(Rect2(p-Vector2(53,42),Vector2(106,100))):
			continue
		if k%3!=0 and absf(p.y-RAIL_Y)>152:
			var id: int = [0,0,2,0,4,6,7][rng.randi_range(0,6)]
			var w := rng.randf_range(143,300)
			if not _spare(p,Vector2(w*0.61,136)):
				continue
			if id==4 or id==7:
				w*=0.57
			wild_plants+=1
			prop("forest",id,p,w,Vector2(w*0.38,47),false,true,Color(1,rng.randf_range(0.91,1),rng.randf_range(0.83,1)))
		else:
			wild_plants+=1
			prop("forest",rng.randi_range(8,9),p,rng.randf_range(39,111),Vector2.ZERO,true,false)

extends "res://ui/expedition/village_scenes.gd"

# 演出时仍用镇上的坐标。用战斗区已检查过的落脚点摆人物，避开屋顶、树和栏杆。
func _guest(offset: Vector2, others := []) -> Vector2:
	return run.battle.field._spot(run.focus()+offset,[run.focus()]+others)

func _draw_interlude() -> void:
	var scene := run.scene
	var here := run.focus()
	var dir := 1 if here.x<=run.point().x else -1
	if not run.battle:
		_completed_work(Rect2(here-Vector2(1000,670),Vector2(2000,1340)))
	match scene.id:
		"ride":
			_shuttle(scene,here)
			return
		"cart": _fruit_cart(scene,here,dir)
		"signal": _signal(scene,here,dir)
		"rails":
			_grandparents(run.companion,run.tale.companion)
			festival(13,run.last_stop+Vector2(116,-12),98)
			festival(2,run.last_stop+Vector2(281,8),147)
		"ribbon": _ribbon(scene,here,dir)
		"station": _station(scene,here,dir)
		"board":
			_board(scene,here,dir)
			return
		"stream": festival(2,run.last_stop+Vector2(126,-24),128)
		"fair","relay": _switch_on(scene,here)
	shadow(here,run.walker.height*0.29)
	art.person(self,run.walker,here,run.walker.height)
	if scene.id=="fair":
		var tip := here+Vector2(48,-114-86*scene.progress(0,0.71))
		draw_line(here+Vector2(27,-73),tip,Color("784221"),6,true)
		festival(9+run.tale.colors[0],tip+Vector2(19,60),75)

func _fruit_cart(scene: Run.Interlude, here: Vector2, dir: int) -> void:
	var farmer := _guest(Vector2(216*dir,7))
	var dest := _guest(Vector2(-173*dir,84),[farmer])
	var arriving := scene.progress(0,2.3)
	var cart := dest+Vector2(-124*dir*(1-arriving),-absf(sin(arriving*PI*6))*4)
	shadow(cart,63)
	prop(6,cart,161)
	shadow(farmer,41)
	Art.figure(self,0,farmer,156)
	var pass_apple := scene.progress(0.55,1.58)
	if scene.age<2.7:
		var fruit := farmer.lerp(here,pass_apple)-Vector2(23*dir,64+sin(pass_apple*PI)*74)
		icon(8,fruit,51,-0.37,Color(1,1,1,1.0-scene.progress(1.45,2.59)))
	var fall := scene.progress(2.29,3.72)
	if fall>0:
		var gear := cart+Vector2(dir*(19+86*fall),14*fall)
		shadow(gear,30)
		var bounce := absf(sin(fall*TAU*1.5))*(1-fall)*88.0
		item(1,gear-Vector2(0,35+bounce),79,fall*TAU*1.5)
		if scene.beat()==1:
			_nameplate("钟楼的齿轮",gear-Vector2(0,115))

func _signal(scene: Run.Interlude, here: Vector2, dir: int) -> void:
	var dial := C.zone(5)-Vector2(0,238)
	for i in 3:
		var a := scene.progress(i*0.76+0.2,i*0.76+1.97)
		if a>0 and a<1:
			for side in [-1,1]:
				var angle := PI if side==-1 else 0.0
				draw_arc(dial,80+a*249,angle-0.48,angle+0.48,31,Color(1,0.9,0.47,1-a),7,true)
	var maker := _guest(Vector2(185*dir,-44))
	festival(2,maker,150)
	var sender := _guest(Vector2(429*dir,120),[maker])
	var arrived := scene.progress(2.1,3.64)
	if arrived>0:
		var foot := sender+Vector2(dir*(1-arrived)*125,absf(sin(arrived*PI*4))*6)
		festival(3,foot,149,Color(1,1,1,minf(1.0,arrived*3)))
		if scene.beat()==1:
			_nameplate("桥头需要帮忙！",foot-Vector2(0,184+sin(scene.age*4)*4))

func _ribbon(scene: Run.Interlude, here: Vector2, dir: int) -> void:
	var family := _guest(Vector2(214*dir,18))
	var other := _guest(Vector2(348*dir,8),[family])
	var pace := scene.progress(0,1.56)
	var walk := Vector2(-79,3*sin(pace*PI*6))*(1-pace)
	_relative(0,other+walk,pace<1)
	_grandparents(family+walk,run.tale.companion)
	var side := 1 if run.tale.companion==1 else -1
	var boy := family+Vector2(31*side,0)
	var wind := scene.progress(1.9,4.68)
	if wind>0:
		var cloth := boy+Vector2(side*(43+246*(1-wind)), -25-222*(1-wind)+22*sin(5*PI*wind))
		festival(8,cloth,72)
		if wind>=1:
			_nameplate("旧彩旗",boy-Vector2(0,175))

func _station(scene: Run.Interlude, here: Vector2, dir: int) -> void:
	var pole := _guest(Vector2(302*dir,-98))
	_lantern_line(pole-Vector2(0,151),run.tale.colors)
	var station := _guest(Vector2(197*dir,110),[pole])
	var walk := scene.progress(1.95,3.98)
	if walk>0:
		var pt := station+Vector2(133*dir*(1-walk),4*sin(walk*PI*4))
		shadow(pt,37)
		festival(3,pt,157,Color(1,1,1,minf(walk*4,1)))
		if scene.beat()==1:
			var height := scene.progress(3.45,4.3)
			icon(14,pt+Vector2(-58*dir,-66-73*height),77*height,0.18*sin(scene.age*4))

func _board(scene: Run.Interlude, here: Vector2, dir: int) -> void:
	var carriage := C.zone(11)+Vector2(546,-232)
	_lantern_line(carriage-Vector2(0,233),run.tale.past[3].colors)
	# 祖孙在检票后已经坐好。从两扇车窗里露出脸，等家人赶来。
	for who in 2:
		var src: Rect2=Art.FESTIVAL_RECTS[who]
		var seat := carriage+Vector2(-62+who*62,-112)
		var rise := scene.progress(1.8+who*0.33,2.8+who*0.33)
		if rise>0:
			var h := 38*rise
			src.size.y=src.size.x*h/41
			draw_texture_rect_region(Art.FESTIVAL,Rect2(seat+Vector2(-20,19-h),Vector2(41,h)),src)
	if scene.age>3.12:
		var who := "奶奶" if run.tale.past[2].companion==0 else "弟弟"
		_nameplate(who+"留好了座位",carriage-Vector2(0,279),PAPER)
	# 镜头从场地移向站台时四个人一同跟上。只画演出中的脚步，存档里的位置保持不动。
	var queue := []
	var step := scene.progress(0.1,1.95)
	for i in 4:
		var spot := here if i==0 else _guest(Vector2((7+i*147)*dir,-54),queue)
		queue.append(spot)
		var end := carriage+Vector2((i-1.5)*dir*139,100+15*(i%2))
		var walk := scene.progress(1.35+i*0.08,4.1+i*0.14)
		var start := spot if i==0 else spot+Vector2(dir*73,26)*(1-step)
		var face := (end-spot).normalized() if walk<1 else (carriage-end).normalized()
		if walk==0:
			face=Vector2(-dir if i>0 else dir,0)
		_relative(i-1,start.lerp(end,walk),walk<1 and (i>0 or walk>0),Color.WHITE,face)

func _switch_on(scene: Run.Interlude, here: Vector2) -> void:
	var post := run.last_stop
	var power := scene.id=="relay"
	var worker := post-Vector2(218,2)
	var active := scene.progress(0.04,0.89)
	worker.x+=132*active
	worker.y+=4*sin(active*PI*4)-78*(1-smoothstep(0,137,here.distance_to(worker)))
	shadow(worker,39)
	festival(3,worker,139)
	if power:
		for i in 3:
			var bulb := post+Vector2(107+i*76,-70)
			draw_circle(bulb,35,INK)
			draw_circle(bulb,31,MINT if scene.age>=0.4+0.51*i else PAPER)
			item(STATION_ICONS[run.lights[i]],bulb,54)
	else:
		var shift := 1 if here.x<=post.x else -1
		var lights := post+Vector2(240*shift,-69)
		_lantern_line(lights,run.tale.colors)
		if scene.beat()==1:
			var blink := 0.5+0.5*sin(scene.age*6)
			festival(9,lights+Vector2(165,87-54*blink),60+13*blink)

func _shuttle(scene: Run.Interlude, here: Vector2) -> void:
	var arrive:=scene.progress(0,0.79)
	var leave:=scene.progress(1.32,2.5)
	var car:=here+Vector2(-1060*(1-arrive)+1350*leave,60)
	var step:=scene.progress(0.68,1.17)
	var lift:=sin(PI*step)*34
	draw_rect(Rect2(here-Vector2(1300,-45),Vector2(2600,22)),Color("553825"))
	draw_line(here+Vector2(-1300,49),here+Vector2(1300,49),GOLD,4)
	art.sprite(self,"rail",0,car+Vector2(323,0),313)
	art.sprite(self,"rail",1,car,332)
	festival(3,car+Vector2(218,-52),94)
	if step<1:
		var foot:=here+Vector2(-83*step,94-52*step-lift)
		art.person(self,run.walker,foot,run.walker.height)
	else:
		art.person(self,run.walker,car-Vector2(66,54),58)
	for i in 6:
		var age:=fposmod(scene.age+i*0.19,1.14)
		draw_circle(car+Vector2(420-76*age,-150-age*92),9+age*14,Color(1,0.97,0.9,0.62-age*0.5))

extends "res://ui/expedition/arena.gd"

# 这些小场景直接画在镇上的落脚点。活动结束后再回来，还能看到孩子做过的事。
const STATION_ICONS := {4:10,5:2,7:8}

func _nameplate(label: String, pos: Vector2, ink := GOLD) -> void:
	var width := art.width(label,22)+31
	box(Rect2(pos-Vector2(width*0.5,24),Vector2(width,41)),SHADE,12,ink,1.5)
	text(label,pos.x,pos.y+5,22,ink)

func _grandparents(p: Vector2, who: int) -> void:
	var sign_x := 1 if who==1 else -1
	var adult := p-Vector2(sign_x*29,4)
	var boy := p+Vector2(sign_x*31,4)
	shadow(adult,34)
	shadow(boy,25)
	festival(0,adult,124)
	festival(1,boy,91)

func _footprints(p: Vector2, is_next: bool) -> void:
	ellipse(p,49,Color("285744b0"),GOLD if is_next else PAPER,3)
	for foot in 2:
		var q := p+Vector2(foot*13-8,foot*19-10)
		draw_circle(q-Vector2(7,0),4,PAPER)
		draw_line(q+Vector2(2,0),q+Vector2(10,0),PAPER,10,true)

func _indoor_loot() -> void:
	if run.tale and room_id==run.plan.room and room_id==6:
		_clock_shop()
	elif run.tale and room_id==run.plan.room and room_id==17:
		_ticket_hall()
	else:
		super._indoor_loot()

func _clock_shop() -> void:
	var p := Vector2(772,347)
	var ready := run.flags.get("pendulum",false) as bool
	var count := 3 if ready else run.tale.step
	var tick := run.scene.age if run.scene else run.elapsed
	var base := p+Vector2(185,118)
	shadow(base,41)
	festival(2,base,158)
	if not ready and not run.is_working():
		_nameplate("钟表师傅",base-Vector2(0,189))
	shadow(p+Vector2(0,126),136)
	box(Rect2(p-Vector2(129,104),Vector2(258,229)),Color("723e24"),32,Color("3c251b"),6)
	box(Rect2(p-Vector2(124,103),Vector2(248,218)),Color("956137"),29,Color("e4bb74"),5)
	box(Rect2(p-Vector2(111,91),Vector2(222,195)),Color("412c23"),23,Color("613b22"),4)
	for side in [-1,1]:
		for sign_y in [-1,1]:
			draw_circle(p+Vector2(112*side,sign_y*94+6),4,GOLD)
	for i in 3:
		var spot: Vector2=p+[Vector2(-47,-34),Vector2(0,52),Vector2(53,-34)][i]
		if i>=count:
			ellipse(spot,39,Color("321d17"),GOLD if i==count else Color("ac8665"),3)
			text(str(i+1),spot.x,spot.y+10,28,GOLD if i==count else EDGE)
			continue
		var angle := 0.0
		if i==1:
			angle=0.23+(0.43*sin(tick*4.08) if ready else 0.0)
			spot=p+Vector2(0,5)+Vector2.DOWN.rotated(angle-0.23)*46
		elif ready:
			angle=tick*(1.38 if i==0 else -0.54)
		var ease := 1.0
		if i==count-1:
			if run.scene:
				ease=run.scene.progress(0,0.32)
			elif not ready:
				ease=smoothstep(0,0.26,0.26-run.door_time)
		item(i+1,(run.position_inside-Vector2(0,81)).lerp(spot,ease),104,angle)

func _ticket_hall() -> void:
	var p := run.room.loot
	var stage := 3 if run.flags.get("ticket",false) else run.tale.step
	var official := p+Vector2(49,-50)
	var queue := run.scene and run.scene.id=="queue"
	var time := run.scene.age if queue else 0.0
	if run.tale.is_series:
		_lantern_line(p+Vector2(303,-272),run.tale.past[3].colors)
	shadow(official,37)
	festival(3,official,149)
	if stage<2 or queue:
		for who in 2:
			var start := p+Vector2(-112-66*who,-41+who*8)
			var at := official+Vector2(-69-42*who,29+26*who)
			var t := time-who*0.58
			var pt := start.lerp(at,smoothstep(0.07,1.21,t)).lerp(p+Vector2(-148,-198),smoothstep(1.52,3.06,t))
			pt.y-=absf(sin(t*9))*4 if t>0 and queue else 0.0
			var tint := Color(1,1,1,1.0-smoothstep(2.43,3.07,t))
			festival(who,pt,137 if who==0 else 101,tint)
			if queue and t>0.87 and t<1.56:
				icon(15,pt+Vector2(39,-59),54,0.1,tint)
	if stage==1:
		_footprints(run.inside_goal(),true)
		_nameplate("站在这里",run.inside_goal()+Vector2(25,-81))
	elif stage==3:
		var age := run.scene.age if run.scene else 3.0
		var spot := official+Vector2(-136,-72)-Vector2(0,33*smoothstep(1.12,1.7,age))
		var stamp := spot+Vector2(34,-11)
		icon(15,spot,154,-0.12)
		if age>=0.83:
			draw_circle(stamp,27,Color("fff3da"))
			draw_arc(stamp,26,0,TAU,36,Color("b44930"),4,true)
			text("验",stamp.x,stamp.y+9,27,Color("ab3d24"))
		if age<1.08:
			var lift := 66*(1.0-smoothstep(0.41,0.83,age)+smoothstep(0.83,1.09,age))
			box(Rect2(stamp-Vector2(28,24+lift),Vector2(56,24)),Color("bb5a33"),6,Color("713623"))
			draw_circle(stamp-Vector2(0,31+lift),16,Color("995029"))
	elif not queue:
		_nameplate(["请奶奶先走","","轮到你盖章"][stage],official-Vector2(14,181))

func _lantern_line(p: Vector2, colors: Array) -> void:
	for i in 2:
		var anchor := p+Vector2(158*(i*2-1),0)
		draw_line(anchor,anchor+Vector2(0,133),Color("63381b"),9,true)
		draw_circle(anchor,7,Color("e3b368"))
	var knots := PackedVector2Array()
	for i in 17:
		knots.append(p+Vector2((i-8)*19.75,sin(PI*i/16.0)*20))
	draw_polyline(knots,Color("59351f"),5,true)
	draw_polyline(knots,Color("e2b062"),2,true)
	for i in 3:
		var knot := knots[3+5*i]
		if i<colors.size():
			festival(9+colors[i],knot+Vector2(2*sin(elapsed_ui*2+i),84),85)
		else:
			draw_line(knot,knot+Vector2(0,22),Color("8c5428"),4,true)
			draw_circle(knot+Vector2(0,24),6,GOLD)

func _trail_items(site: Dictionary, is_selected: bool) -> void:
	if not is_selected:
		_nameplate(site.name if site.station>=0 else "回到主线",site.at-Vector2(0,64))
		return
	var t := run.tale
	var index := t.trail_step(site.action)
	if site.action=="wash":
		festival(6,site.at,123)
		for j in index:
			_holding_apple(j,t.points[j])
	for i in range(index,t.points.size()):
		var p := t.points[i]
		var is_next := i==index
		var lift := 3.0*sin(elapsed_ui*3.2) if is_next else 0.0
		var tilt := 0.27*i-0.3
		if site.action=="cross":
			_footprints(p,is_next)
		else:
			shadow(p,33)
			match site.action:
				"rally":
					_grandparents(p,0)
					festival(3,p+Vector2(-116,4),143)
				"wash": festival(i,p,128 if i==0 else 94)
				"station": item(STATION_ICONS[site.station],p-Vector2(0,54),88)
				"paper": festival(4,p+Vector2(0,lift),59)
				"gear": item(1,p-Vector2(0,35-lift),78,tilt+elapsed_ui*0.5)
				"wood": item(4,p-Vector2(0,42-lift),96,tilt)
				"shore": festival(8,p+Vector2(0,lift),69)
				"key":
					festival(3,p-Vector2(89,5),143)
					icon(14,p-Vector2(0,35-lift),93)
		if is_next and run.card_sets.is_empty():
			var caption: String=Run.Tale.TRAILS[site.action][i]
			var sign_pos := p-Vector2(0,176 if site.action in ["key","wash","rally"] else 107)
			if absf(p.x-run.outside.x)<art.width(caption,22)*0.5+91 and sign_pos.y<run.outside.y+38:
				sign_pos.y=minf(sign_pos.y,run.outside.y-run.walker.height-44)
			_nameplate(caption,sign_pos)
	if site.action=="paper":
		festival(5,site.at+Vector2(98,-120),82)
	elif site.action=="gear":
		prop(6,t.points[0]+Vector2(-51,-72),115)

const PASS_TIME := 0.52

func _holding_apple(who: int, p: Vector2) -> void:
	festival(who,p,128 if who==0 else 94)
	var m := run.hand_motion
	if m.get("action")=="wash" and m.to==p and run.elapsed-m.start<PASS_TIME:
		return
	icon(8,p+Vector2(16,-54),37)

func _collect_motion() -> void:
	var m := run.hand_motion
	if m.is_empty():
		return
	var t := clampf((run.elapsed-m.start)/(1.6 if m.action=="rally" else PASS_TIME),0,1)
	if t>=1:
		return
	var p: Vector2=m.from.lerp(m.to,t)-Vector2(0,74*sin(PI*t))
	var size := 62.0*(1.0-smoothstep(0.68,1.0,t))
	match m.action:
		"rally":
			_grandparents(m.from,0)
			festival(3,m.from+Vector2(-116,4),143)
			var tip: Vector2=m.to+Vector2(43+23*sin(4*PI*t),-138-54*sin(t*PI))
			draw_line(m.to+Vector2(17,-72),tip,Color("794626"),7,true)
			festival(8,tip+Vector2(20,56),62)
		"wash": icon(8,p+Vector2(16*t,-61+7*t),42-5*t)
		"paper": festival(4,p,size)
		"gear": item(1,p-Vector2(0,34),size,t*TAU)
		"wood": item(4,p-Vector2(0,39),size*1.5,-0.3+t)
		"shore": festival(8,p,size)
		"key": icon(14,p-Vector2(0,35),size,t*PI)

func _work_site(site: Dictionary, is_selected: bool) -> void:
	var p: Vector2=site.at
	var h := 166
	var step := run.tale.step if is_selected else 0
	var name_text: String=site.task
	match site.action:
		"wash":
			festival(6,p,132)
			if step>=1:
				draw_line(p-Vector2(-5,99),p-Vector2(1,72),Color("91e3f6d4"),6,true)
			if step>=2:
				festival(7,p+Vector2(-54,-85),47)
		"chime":
			for i in 2:
				var note := p+Vector2(109*(i*2-1),-12)
				if run.is_working() and step>0 and i==step-1:
					note.y-=sin(PI*run.door_time/0.26)*12
				prop(8,note,108 if i==0 else 77)
				text("大钟" if i==0 else "小钟",note.x,note.y+27,20,PAPER,true,5)
		"care": _grandparents(p,0)
		"rail":
			festival(13,p+Vector2(116,-12),98)
			h=137
		"wheel":
			_canal(false)
			festival(2,p+Vector2(126,-24),123)
		"paint":
			_lantern_line(p+Vector2(245,-143),run.tale.colors)
			festival(8,p+Vector2(112,-6),59)
			h=180
		"park","power":
			festival(3,p-Vector2(218,2),136)
			item(6,p-Vector2(0,52),106)
			if site.action=="power":
				for i in 3:
					var bulb := p+Vector2(99+i*67,-88)
					draw_circle(bulb,31,INK)
					draw_circle(bulb,27,MINT if C.STATIONS[i] in run.lights else PAPER)
					item(STATION_ICONS[C.STATIONS[i]],bulb,47)
		"station":
			festival(12,p,159)
			var angle := elapsed_ui*1.7 if site.station==4 else 0.0
			item(STATION_ICONS[site.station],p-Vector2(0,71),58,angle)
			name_text=site.name+"　"+run.tale.partner(run.kit.hero_id,site.station)
			h=191
	if not run.is_working() or not is_selected:
		_nameplate(name_text,p-Vector2(0,h),GOLD if is_selected else PAPER)

func _completed_work(frame: Rect2) -> void:
	if run.story==4 and not run.tale.past.is_empty():
		var colors: Array=run.tale.past[-1].get("colors",[])
		if colors.size()==3:
			var station := C.door(17)+Vector2(238,-160)
			if frame.has_point(station):
				_lantern_line(station,colors)
	for row in run.history:
		var p: Vector2=row.site.at
		if not frame.has_point(p):
			continue
		match row.site.action:
			"paper":
				festival(5,p+Vector2(98,-120),82)
				festival(14,p+Vector2(-81,12),87)
			"wash":
				festival(6,p,123)
				festival(15,p+Vector2(117,0),86)
				for i in run.apple_guests.size():
					_holding_apple(i,run.apple_guests[i])
			"chime": prop(8,p,94)
			"shore": festival(14,p,92)
			"wheel": _canal(true)
			"paint": _lantern_line(p+Vector2(245,-143),run.tale.colors)
			"park","power":
				var on := not run.scene or run.scene.age>=(1.0 if row.site.action=="park" else 2.1)
				item(7 if on else 6,p-Vector2(0,44),90)
			"station":
				festival(12,p,130)
				item(7,p-Vector2(0,54),47)
				_nameplate("已送电",p-Vector2(0,154),MINT)

# 家人始终从没选中的三个人里来，自己演的角色不会在街角又出现一次。
func _relative(which: int, foot: Vector2, is_walking: bool, tint := Color.WHITE, facing := Vector2.ZERO) -> void:
	var id := (run.kit.hero_id+which+1)%4
	var h: float=C.HERO_HEIGHT[id]*1.38
	var actor := Actor.new(C.HEROES[id].id,foot,1,0,0,h)
	actor.is_walking=is_walking
	actor.face=Vector2.RIGHT if foot.x<(run.battle.hero.pos.x if run.battle and not run.scene else run.outside.x) else Vector2.LEFT
	if facing!=Vector2.ZERO:
		actor.face=facing
	actor.stride=fmod(elapsed_ui*1.65+which*0.22,1.0)
	shadow(foot,h*0.26)
	art.person(self,actor,foot,h,tint)

func _canal(is_clean: bool) -> void:
	var race := C.zone(7)+Vector2(0,322)
	var age := run.scene.age if run.scene and run.scene.id=="stream" else 10.0
	var pull := smoothstep(0.06,0.95,age) if is_clean else 0.0
	if pull<1.0:
		var bag := race+Vector2(-149,27).lerp(Vector2(64,-145),pull)
		festival(4,bag-Vector2(0,sin(PI*pull)*52),73,Color(1,1,1,1.0-smoothstep(0.8,1.0,pull)))
	festival(14,race+Vector2(-224,127),76)
	for i in 2:
		var t := run.clock()*2.1+i*1.66
		var swim := smoothstep(0.7+i*0.92,2.86+i*0.92,age) if is_clean else 0.0
		var x := lerpf(-269-53*i,316-73*i,swim)+sin(t)*23
		# 鱼依次钻过栈桥，始终能在水里找到至少一条。
		if absf(x)<132:
			continue
		var fish := race+Vector2(x,i*41-19+sin(t*1.4)*7)
		var fin := fish-Vector2(6,0)
		var tail := fin-Vector2(20,sin(5*t)*4)
		var tint := Color("f5913d") if i==0 else Color("f37855")
		draw_colored_polygon(PackedVector2Array([fin,tail-Vector2(0,10),tail+Vector2(0,10)]),tint)
		ellipse(fish+Vector2(7,0),18,tint,Color("9c562d"),1.8)
		draw_arc(fish+Vector2(2,-7),7,PI*0.94,TAU,12,Color("ffdc92"),2,true)
		draw_circle(fish+Vector2(17,-2),3,INK)
		draw_circle(fish+Vector2(31,-6-4*sin(t)),3,Color("dcffffc5"),false,1.5,true)

func _story_scene() -> void:
	var p := run.last_stop
	var t := smoothstep(0.0,1.45,3.6-run.scene_time)
	var tint := Color(1,1,1,smoothstep(0,0.7,run.scene_time))
	var lift := 4*sin(elapsed_ui*3.6)
	if run.history.is_empty():
		shadow(p,38)
		match run.story:
			0: Art.figure(self,0,p,137+lift,tint)
			1: festival(2,p,136+lift,tint)
			2: _relative(1,p,false,tint)
			3: festival(1,p,103+lift,tint)
			4: _relative(2,p,false,tint)
		return
	var action: String=run.history[-1].site.action
	var hand := p+Vector2(-188+76*t,lift)
	var pass_item := p+Vector2(-100*t,-54-60*sin(t*PI))
	match action:
		"fight":
			match run.story:
				0: _handoff(p,1)
				1: item(3,pass_item,75,t*PI)
				2: festival(13,hand,94,tint)
				3: festival(1,hand,103,tint)
		"chime":
			festival(2,hand,136,tint)
			item(2,pass_item,63,t*TAU)
		"wood","rail": _relative(1,hand,t<1,tint)
		"care": festival(13,p+Vector2(115,lift),73,tint)
		"cross": _grandparents(hand,run.tale.companion)
		"wheel","paint": festival(1,hand,105,tint)
		"wind","water","bell","park","power":
			festival(10,p+Vector2(64,-80-84*t),79,tint)
		"house":
			if run.story==0:
				_handoff(p,3)
			else:
				festival(2 if run.story==1 else 3,hand,133,tint)

func _farewell(foot: Vector2) -> void:
	var t := smoothstep(0.0,1.3,3.6-run.scene_time)
	var side := 1 if foot.x<Field.CENTER.x else -1
	var anchor := foot+Vector2(side*(266-123*t),12)
	match run.story:
		0: Art.figure(self,0,anchor,136)
		1: festival(2,anchor,140)
		2: _grandparents(anchor,run.tale.companion)
		3: festival(3,anchor,135)
		4:
			for i in 3:
				_relative(i,anchor+Vector2(side*i*108,-22*(i%2)),t<1)

# 在真实的交货位置完成动作。走开、转向和打开地图都不必等动画播完。
func _handoff(p: Vector2, finished: int) -> void:
	var age := 3.6-run.scene_time
	var t := smoothstep(0,1.4,age)
	var tint := Color(1,1,1,smoothstep(0.0,0.75,run.scene_time))
	if run.story==0 and finished<=2:
		var dest := p+Vector2(-90,-31)
		prop(7,dest+Vector2(0,36),119,tint)
		for j in 4:
			var progress := smoothstep(0.18*j,0.18*j+0.74,age)
			var from := p+Vector2(-74+j*52,4+sin(j*6.7)*22)
			var apple := from.lerp(dest+Vector2(-25+17*j,-14-12*(j%2)),progress)
			apple.y-=sin(progress*PI)*88
			icon(8,apple,35,progress*PI*2,tint)
	elif run.story==0 and finished==3:
		Art.figure(self,0,p-Vector2(185,-21),126,tint)
		item(9,p-Vector2(163-t*83,49+48*sin(t*PI)),54,1.25-t)
	elif run.story==1:
		prop(8,p+Vector2(-113,0),103,tint)
		item(1,p+Vector2(-95*t,-46-85*sin(PI*t)),71,TAU*t)
	elif run.story==2:
		prop(4,p,151,tint)
		Art.figure(self,6,p+Vector2(-80-188*t,sin(t*PI*6)*4),111,tint)
	elif run.story==4 and finished==1:
		icon(14,p-Vector2(0,36+118*t),90,PI*t*2,tint)
	elif run.story in [3,4] and finished<=5:
		var zone: int=run.history[finished-1].zone
		var anchor: Vector2=run.town.devices.get(zone,Vector2.INF)
		if p.distance_to(anchor)>10:
			item(7 if t>0.32 else 6,p-Vector2(0,40),93)
		for i in 3:
			var light := smoothstep(i*0.28,i*0.28+0.61,age)
			if light>0.01:
				item(11,p+Vector2((i-1)*87,-48-light*107),54*light,sin(4*age+i)*0.1)
	else:
		Art.figure(self,0,p+Vector2(-85*t,4*sin(PI*5*t)),124,tint)

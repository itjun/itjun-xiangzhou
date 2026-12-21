extends "res://ui/expedition/story_scenes.gd"

# 地图层负责河谷的地面和建筑，这一层画随故事变化的人、货物和路标。
# 战斗只换绘制坐标的原点，镇上的坐标、朝向和脚步都不变。
var frame := Rect2()
var destination := Vector2.INF
var last_time := 0.0

func refresh(camera: Vector2, extent: Vector2, clock_time: float) -> void:
	last_time=elapsed_ui
	elapsed_ui=clock_time
	if run.room:
		scale=C.SCREEN/C.INDOORS
		position=Vector2(0,-70)
		queue_redraw()
		return
	frame=Rect2(camera,extent).grow(226)
	scale=C.SCREEN/extent
	position=(-camera)*scale
	queue_redraw()

func _draw() -> void:
	if not run:
		return
	if run.room:
		draw_inside(maxf(0,elapsed_ui-last_time))
		return
	if run.is_showing():
		_draw_interlude()
		return
	_doors()
	if run.tale:
		_neighborhood()
		_fireflies()
	for i in run.camps.size():
		var site: Dictionary=run.camps[i]
		if not frame.has_point(site.at) or run.camp==i:
			continue
		if site.kind=="tower":
			prop(0,site.at,108)
			draw_circle(site.at-Vector2(0,171),14,GOLD if site.id in run.cleared else Color("6dbce4"))
		elif site.id not in run.cleared:
			var look: String="walker" if site.kind=="pack" else {0:"pot",5:"drum",6:"drum",7:"door"}[site.zone]
			var scout := Actor.new(look,site.at,1,0,0,105)
			art.person(self,scout,site.at,105,Color.WHITE,true)
			if site.kind=="elite":
				_nameplate("精英",site.at-Vector2(0,131))
	if run.battle:
		if run.tale and run.story==3 and run.stage>=4:
			var offset := Vector2(-254 if run.stage==4 else 0,-242)
			_lantern_line(run.point()+offset,run.tale.colors)
		if run.battle.escort!=Vector2.ZERO:
			var foot := run.battle.escort
			var is_safe := run.battle.in_shelter()
			ellipse(foot,Battle.SHELTER,Color("a4c68736"),Color("487552bd") if is_safe else Color("aa885686"),3)
			_companion(foot)
			var message := "掩护中" if is_safe else "靠近减伤"
			if not is_safe and not run.battle.field.escort_stops.is_empty():
				message="跟上祖孙"
			text(message,foot.x,foot.y-134,19,PAPER if is_safe else GOLD,true,4)
		draw_field()
		if run.phase=="arrival" and run.tale:
			_farewell(run.battle.hero.pos)
		elif run.phase=="arrival":
			_handoff(run.battle.hero.pos+Vector2(-112,10),run.stage)
		return
	if run.tale:
		_completed_work(frame)
	for chest in run.growth_boxes():
		if frame.has_point(chest.at) and chest.id not in run.treasures:
			red_box(chest.at,false,false,true)
	for box_data in run.caches:
		if frame.has_point(box_data.at) and (not box_data.open or run.outside.distance_to(box_data.at)<465):
			red_box(box_data.at,box_data.open)
	for i in run.sites.size():
		if run.tale and (run.tale.step>0 or run.is_working()) and i!=run.stop:
			continue
		var site: Dictionary=run.sites[i]
		if run.tale and site.action in Run.Tale.TRAILS and (site.action!="wash" or not run.tale.points.is_empty() and i==run.stop):
			_trail_items(site,i==run.stop)
		elif frame.has_point(site.at) and site.room<0:
			_site(site,i==run.stop)
	if destination.is_finite() and frame.has_point(destination):
		ellipse(destination,21,Color("fff1bd61"),Color("66461b"),3)
		ellipse(destination,16,Color.TRANSPARENT,PAPER,2)
	if run.scene_time>0 and frame.has_point(run.last_stop):
		if run.tale:
			_story_scene()
		elif run.history.is_empty():
			shadow(run.last_stop,38)
			Art.figure(self,0,run.last_stop,127)
		else:
			_handoff(run.last_stop,run.stage-1)
	if run.is_escorting():
		_companion(run.companion)
	shadow(run.outside,run.walker.height*0.29)
	art.person(self,run.walker,run.outside,run.walker.height)
	_collect_motion()

func _doors() -> void:
	for id in C.HOUSES.size():
		var p := C.door(id)
		if frame.has_point(p):
			var is_goal := id==run.plan.room
			var title: String=C.HOUSES[id][0]
			if is_goal:
				title+="　"+run.plan.task()
			var w := art.width(title,22)+34
			var board := p-Vector2(w*0.5,181 if p.distance_to(run.outside)<127 else 124)
			box(Rect2(board,Vector2(w,41)),Color("663c24") if is_goal else Color("143833ea"),10,GOLD if is_goal else PAPER)
			text(title,p.x,board.y+28,22,GOLD if is_goal else PAPER)
			draw_rect(Rect2(p-Vector2(43,11),Vector2(86,24)),Color("ad5037"))
			var lamp := p+Vector2(55,-66)
			draw_circle(lamp,26,Color("ffd87744"))
			draw_circle(lamp,13,GOLD)
			var badge := "✓" if id in run.visited else ("箱" if id in [2,5,11,12,13,16] else ("心" if id in [0,8,9,14] else "！"))
			text(badge,board.x+w+16,board.y+29,23,GOLD if badge=="箱" else PAPER,true,5)
			ellipse(p,32,Color("fff1c645"),Color("ffeebdbe"),3)
		var back := run.town.back_doors[id]
		if frame.has_point(back) and run.outside.distance_to(back)<300:
			text("侧门",back.x,back.y-20,21,PAPER,true,6)
	for key in run.town.gates:
		if key in ["park","station"]:
			var bounds: Rect2=run.town.gates[key]
			for side in [bounds.position,bounds.end]:
				_chapter_fence(Rect2(side.x-18,bounds.position.y,36,bounds.size.y))
				_chapter_fence(Rect2(bounds.position.x,side.y-18,bounds.size.x,36))
			continue
		if key in Run.Tale.EDGES:
			_chapter_fence(run.town.gates[key])
			continue
		var gate: Vector2=run.town.movable[key]
		if frame.has_point(gate) and gate.distance_to(run.outside)<292:
			var label: String={"cart":"挡路的推车","latch":"便道","garden":"庄园主楼有钥匙"}[key]
			text(label,gate.x,gate.y-129,21,GOLD,true,5)

func _chapter_fence(strip: Rect2) -> void:
	if not frame.intersects(strip):
		return
	var is_vertical := strip.size.y>strip.size.x
	var center := strip.get_center()
	var axis := Vector2.DOWN if is_vertical else Vector2.RIGHT
	var foot := Vector2(center.x,run.outside.y) if is_vertical else Vector2(run.outside.x,center.y)
	var span := 104 if is_vertical else 156
	var anchor := center+axis*floorf((foot-center).dot(axis)/span)*span
	for i in range(-10,11):
		var p := anchor+axis*i*span
		if not frame.has_point(p) or not strip.grow(1).has_point(p):
			continue
		if is_vertical:
			shadow(p,16)
			draw_line(p,p+Vector2(0,-64),Color("65371f"),17,true)
			draw_line(p-Vector2(3,0),p-Vector2(3,63),Color("c0854b"),7,true)
			draw_circle(p-Vector2(0,64),9,Color("f2bb66"))
			draw_line(p-Vector2(0,38),p-Vector2(0,38+span),Color("82552c"),7,true)
			draw_line(p-Vector2(0,38),p-Vector2(0,38+span),Color("ebc482"),3,true)
		else:
			prop(4,p,160)
	if foot.distance_to(run.outside)<320:
		_nameplate("先帮乡亲，再来走这条路",foot-Vector2(0,117))

func _companion(p: Vector2) -> void:
	if run.story==0:
		shadow(p,57)
		prop(6,p,136)
	elif run.tale:
		if run.story==2 and not run.battle:
			var back := (p-run.outside).normalized()
			if back!=Vector2.ZERO:
				_relative(0,p+back*99,run.walker.is_walking)
		_grandparents(p,run.tale.companion)
	else:
		shadow(p,34)
		Art.figure(self,6,p,108)
		Art.figure(self,0,p+Vector2(-49,12),93)

func _site(site: Dictionary, is_selected: bool) -> void:
	var p: Vector2=site.at
	var name_text: String=site.get("task",run.plan.task())
	var offset := 122.0
	var is_danger: bool=site.route!="road" or run.plan.is_boss
	var col := Color("873f29") if is_danger else Color("1e5144")
	var ink := GOLD if is_selected else PAPER
	if site.station>=0 and not run.tale:
		name_text="点亮"+C.ZONES[site.station][0]
	shadow(p,48)
	if site.route=="tower":
		offset=226
		prop(0,p,108)
		name_text=site.name.get_slice(" · ",1)
	elif site.route=="elite":
		var look := Plan.new(run.story,run.stage,run.seed_value,site.station,"elite")
		look.locate(run.town,site,run.is_family)
		var scout := Actor.new(["pot","door","drum"][look.elite],p,1,0,0,115)
		scout.face=run.outside-p
		art.person(self,scout,p,115,Color.WHITE,true)
		offset=143
		name_text="精英追兵"
	elif site.get("action") in Run.Tale.WORK:
		_work_site(site,is_selected)
		return
	elif run.plan.is_boss:
		name_text=Stories.BOSSES[run.story]
		var foe := Actor.new(["boss","drum","door","frog","boss"][run.story],p,1,0,0,145)
		if run.story==0:
			Art.figure(self,7,p,151)
		else:
			art.person(self,foe,p,151,Color.WHITE,true)
		offset=176
	elif run.plan.has_power_box():
		var fixed: Vector2=run.town.devices[site.zone]
		if fixed.distance_to(p)<436:
			p=fixed
			offset=151
		else:
			item(6,p-Vector2(0,37),89)
	elif run.story==0 and run.stage<=2:
		prop(7,p,106)
		for i in 4:
			var q := p+Vector2(-104+i*54,13+sin(i*5)*21)
			shadow(q,15)
			icon(8,q-Vector2(0,14),35,0.9-i*0.44)
	elif run.story==0:
		Art.figure(self,0,p,116)
		offset=144
	elif run.story==1:
		item([1,2,3][run.stage-1],p-Vector2(0,47),97)
	elif run.story==2:
		prop(4,p,141)
	elif run.story==3:
		if run.plan.mechanism()=="护灯铃":
			prop(8,p,95)
		else:
			item(5 if run.stage==1 else 6,p-Vector2(0,39),90)
	elif run.stage==1:
		icon(14,p-Vector2(0,39),98)
	elif run.stage==6:
		Art.figure(self,6,p,116)
		offset=142
	else:
		item(6,p-Vector2(0,37),89)
	if run.tale and site.route!="road":
		name_text="可选  "+name_text
	var w := art.width(name_text,22)+34
	box(Rect2(p-Vector2(w/2,offset+25),Vector2(w,40)),col,12,ink,2)
	text(name_text,p.x,p.y-offset+3,22,ink)

var guide_path := PackedVector2Array()
var guide_target := Vector2.INF
var guide_origin := Vector2.INF
var next_search := 0.0
var glow := 0.0

func _fireflies() -> void:
	var dt := clampf(elapsed_ui-last_time,0,0.1)
	glow=move_toward(glow,0.0 if run.battle or run.is_working() else 1.0,dt*3.5)
	if glow<=0:
		return
	if not run.battle and (guide_target!=run.destination() or elapsed_ui>=next_search and guide_origin.distance_to(run.outside)>75):
		guide_target=run.destination()
		guide_origin=run.outside
		next_search=elapsed_ui+0.32
		guide_path=run.town.path(guide_origin,guide_target)
	var foot:=run.focus()
	var start:=0
	for i in mini(12,guide_path.size()):
		if foot.distance_to(guide_path[i])<390 and run.town.can_see(foot,guide_path[i],Run.Town.BODY):
			start=i
	var gap:=55.0+fmod(elapsed_ui*43,52)
	var count:=0
	for i in range(start,guide_path.size()):
		var end:=guide_path[i]
		while foot.distance_to(end)>gap:
			foot=foot.move_toward(end,gap)
			var alpha:=glow*(0.75+0.25*sin(4*elapsed_ui-count))
			draw_circle(foot,16,Color(1,0.79,0.26,0.25*alpha))
			draw_circle(foot,5,Color(1,0.95,0.61,alpha))
			gap=52
			count+=1
			if count==7:
				return
		gap-=foot.distance_to(end)
		foot=end

func _neighborhood() -> void:
	for job in run.chores:
		var p: Vector2=job.at
		if not job.open:
			continue
		if not frame.has_point(p):
			continue
		var done: bool=job.index in run.repaired
		var active: bool=run.busy==job.index
		if active:
			draw_arc(p,53,-PI/2,TAU*(1-run.work_left/1.2)-PI/2,32,GOLD,7,true)
			p.y-=absf(sin(run.work_left*10))*13
		match job.kind:
			"清理":
				if done:
					festival(14,p,65)
				elif job.name=="烂木箱":
					item(4,p-Vector2(0,28),74,0.32)
				else:
					festival(8 if job.name=="破彩旗" else 4,p,73)
			"修复":
				match job.name:
					"路灯","石灯":
						var top:=p-Vector2(0,108 if job.name=="路灯" else 56)
						draw_line(p,top,Color("62504a"),12,true)
						if done:
							for radius in [100,70,40]:
								draw_circle(top,radius,Color("ffda602c"))
						draw_circle(top,21,INK)
						draw_circle(top,16,GOLD if done else Color("857773"))
					"水泵":
						festival(6,p,93)
						for i in 3:
							draw_circle(p+Vector2(16,34*fmod(elapsed_ui+i*0.33,1)-43),6 if done else 3,Color("87ddff"))
					"护栏","路牌":
						var h:=54 if job.name=="护栏" else 90
						draw_line(p,p-Vector2(0,h),INK,10,true)
						draw_line(p-Vector2(52,h),p+Vector2(52,-h if done else -12),Color("dca366"),17,true)
					_:
						if done:
							festival(14,p,50)
			"帮忙":
				Art.figure(self,job.index%3,p,115)
				if done and run.thanked==job.index and run.notice_time>0:
					draw_line(p-Vector2(22,63),p+Vector2(-46+15*sin(elapsed_ui*13),-95),Color("ffcc95"),11,true)
					_nameplate("谢谢你！",p-Vector2(0,153),MINT)
		if not done and p.distance_to(run.outside)<355 and not run.battle:
			_nameplate(job.kind+job.name,p-Vector2(0,154),PAPER)

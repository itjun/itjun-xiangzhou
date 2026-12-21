extends Node2D

const TripPlan := preload("res://game/expedition/plan.gd")
const Tale := preload("res://game/expedition/tale.gd")
const C := preload("res://game/catalog.gd")
const Art := preload("res://ui/art.gd")
const Game := preload("res://game/adventure.gd")
const Actor := preload("res://game/actor.gd")
const Journey := preload("res://game/journey.gd")
const Guide := preload("res://game/guide.gd")
const Book := preload("res://ui/handbook.gd")
const Finale := preload("res://ui/finale.gd")
const Growth := preload("res://game/growth.gd")
const Stories := preload("res://game/stories.gd")
const ELEMENTS := preload("res://art/guide/elements.webp")
const GIFTS := preload("res://art/guide/gifts.webp")
const EXTRAS := [preload("res://art/guide/thunder.webp"),preload("res://art/guide/snow.webp"),
	preload("res://art/guide/ember.webp"),preload("res://art/guide/wind.webp")]
const TREASURES := preload("res://art/guide/treasures.webp")
const VALLEY := preload("res://art/guide/valley.webp")
const PAPER := Color("fff2d4")
const GOLD := Color("ffdc87")
const MINT := Color("b4efc8")
const EDGE := Color("fadc918a")
const INK := Color("183634")
const OFFSET := Vector2(72,3)
const FRAME := Rect2(-OFFSET,C.SCREEN)
const TOWN_RECT := Rect2(30,67,900,600)
const TOWER_START := 30 # 十二个街区和十八栋房屋排在塔标之前。
const CARD_POS := [Vector2(118,160),Vector2(612,160),Vector2(118,364),Vector2(612,364)]
var art: Art
var game: Game
var mode := "title"
var chapter := 0
var guide: Guide
var volumes := {"voice":95,"music":75,"fx":75}
var since := 0.0
var cover: Texture2D
var is_expedition := false
var has_trip := false
var has_old_trip := false
var has_chapter := false
var has_campaign := false
var trip_error := false
var saved := {}
var best := {}
var completed: Array[int] = []
var archive_index := 0
var slots := []
var cursor := 0
var selection := 0
var is_pad := false
var is_muted := false
var error := ""
var hover := ""
var map_id := 0
var map_positions := {}
var map_targets := []
var fade := 0.0
var time := 0.0
var portraits := []
var is_bad_save := false
var saved_hint := 0.0
var ending: Texture2D
var finale := Finale.new()
var indoor_map: Texture2D
var indoor_id := -1

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	position=OFFSET
	for info in C.HEROES:
		var a := Actor.new(info.id,Vector2.ZERO,info.hp,info.speed,info.power,140)
		a.face=Vector2(0.5,1).normalized()
		portraits.append(a)
	if ResourceLoader.exists("res://art/cover.webp"):
		cover=load("res://art/cover.webp")
	else:
		cover=Art.TOWN

func _process(dt: float) -> void:
	time+=dt
	since+=dt
	fade=maxf(0,fade-dt)
	saved_hint=maxf(0,saved_hint-dt)
	queue_redraw()

func screen(value: String) -> void:
	mode=value
	since=0.0
	cursor=0
	hover=""
	slots.clear()
	if value=="map":
		map_positions.clear()
		map_targets=range(TOWER_START)
		for i in game.plan.towers.size():
			if i not in game.run.growth.defended:
				map_targets.append(TOWER_START+i)
		map_id=game.goal_id+12 if game.is_home_goal else game.goal_id
		if game.tower_goal>=0 and TOWER_START+game.tower_goal in map_targets:
			map_id=TOWER_START+game.tower_goal
	if value=="win" and game.run.story==Stories.TRAIN and not ending:
		ending=load("res://art/ending.webp")
	if value=="help":
		cursor=chapter
	if value=="choose":
		cursor=selection
	queue_redraw()

func at(point: Vector2) -> String:
	for i in range(slots.size()-1,-1,-1):
		if slots[i].rect.has_point(point):
			return slots[i].id
	return ""

func selected() -> String:
	if mode=="map":
		return "tower"+str(map_id-TOWER_START) if map_id>=TOWER_START else "mark"+str(map_id)
	if slots.is_empty():
		return ""
	return slots[clampi(cursor,0,slots.size()-1)].id

func navigate(x: int, y: int) -> void:
	hover=""
	if mode=="map":
		map_id=map_targets[posmod(map_targets.find(map_id)+x+y*3,map_targets.size())]
	elif mode=="choose":
		var delta := x+2*y
		if cursor==4:
			cursor=selection
		elif y>0 and cursor>1:
			cursor=4
		else:
			cursor=posmod(cursor+delta,4)
		if cursor<4:
			selection=cursor
	elif mode=="options" and y:
		cursor=posmod(([0,2,4,6,7].find(cursor-(cursor%2 if cursor<6 else 0)))+y,5)
		cursor=[0,2,4,6,7][cursor]
	elif mode=="cards":
		cursor=posmod(cursor+x+y,3)
	elif mode=="help" and not slots.is_empty():
		cursor=posmod(cursor+y+x,8)
		if cursor<7:
			chapter=cursor
	elif slots.size()>0:
		cursor=posmod(cursor+y+x,slots.size())

func _key(key: String, pad: String) -> String:
	return pad if is_pad else key

func _text(text: String, x: float, y: float, size := 20, color := PAPER, center := false, outline := 0) -> void:
	art.label(self,text,Vector2(x,y),size,color,center,outline)

func _box(rect: Rect2, color := Art.DARK, radius := 14, edge := EDGE) -> void:
	art.panel(self,rect,color,radius,edge,1)

func _button(id: String, text: String, rect: Rect2, is_primary := false) -> void:
	var selected_now: bool = hover==id or (hover.is_empty() and slots.size()==cursor and mode not in ["play","map"])
	slots.append({"id":id,"rect":rect})
	var fill := GOLD if selected_now else (Color("2e725f") if is_primary else Color("173e3ce8"))
	art.panel(self,rect,fill,12,GOLD if selected_now or is_primary else Color("baac7c"),2)
	_text(text,rect.get_center().x,rect.get_center().y+8,22,INK if selected_now else PAPER,true)

func _draw() -> void:
	slots.clear()
	match mode:
		"title": _title()
		"choose": _choose()
		"stories": _stories()
		"play": _playing()
		"map": _map()
		"film":
			_film()
			return
		"archive": _archive()
		"win": _end_card()
		"help": _book()
		"cards": _cards()
		"options": _settings()
		"bag": _bag()
		"pause","lost","replace","save_error": _modal()
	if guide and guide.current!="" and mode!="play":
		_caption()
	if not error.is_empty():
		_box(Rect2(145,683,910,48),Color("712a28"))
		_text(error,600,715,21,PAPER,true)
	if fade>0:
		draw_rect(FRAME,Color(0.03,0.1,0.1,fade*4))

func _backdrop(painting: Texture2D=cover) -> void:
	var size := Vector2(C.SCREEN.x,C.SCREEN.x*painting.get_height()/painting.get_width())
	if size.y<C.SCREEN.y:
		size*=C.SCREEN.y/size.y
	draw_texture_rect(painting,Rect2(FRAME.get_center()-size*0.5,size),false)

func _title() -> void:
	_backdrop()
	_box(Rect2(50,75,417,597),Color("0c2d2be9"),26)
	_box(Rect2(61,86,395,575),Color.TRANSPARENT,21,Color("d6c98782"))
	_text("祥  周  镇",258,158,30,GOLD,true)
	draw_line(Vector2(127,178),Vector2(388,178),EDGE,1.5)
	_text("右江河谷",258,257,74,PAPER,true,3)
	_text("今天去哪儿冒险？",258,299,22,MINT,true)
	if has_trip:
		var label := "继续主线" if has_campaign else "继续单章"
		_button("carry","继续冒险" if has_old_trip else label,Rect2(104,326,307,58),true)
		if has_chapter and has_campaign:
			_button("carry_chapter","继续单章",Rect2(104,398,148,51))
			_button("venture","新的冒险",Rect2(263,398,148,51))
		else:
			_button("venture","新的冒险",Rect2(104,398,307,51))
	else:
		_button("venture","开始冒险",Rect2(104,339,307,62),true)
		_text("走进小镇，帮乡亲们解围",258,444,19,MINT,true)
	_button("guidebook","怎么玩",Rect2(104,477,151,51))
	_button("options","声音",Rect2(265,477,146,51))
	if not completed.is_empty():
		_button("archive","重看结局",Rect2(104,561,307 if OS.has_feature("web") else 151,47))
	if not OS.has_feature("web"):
		_button("quit","退出游戏",Rect2(104 if completed.is_empty() else 265,561,307 if completed.is_empty() else 146,47))
	if trip_error:
		_text("冒险存档打不开，重开前会提醒你",258,639,17,GOLD,true)
	else:
		_text("自动普攻，自己决定何时放大招",258,639,17,Color("daecd3"),true)
	var hint := _key("方向键选择    回车确认    F 全屏","十字键选择    A 确认")
	_hint(hint,Vector2(258,706))

func _archive() -> void:
	_backdrop()
	_box(Rect2(50,75,417,597),Color("0c2d2bef"),26)
	_box(Rect2(61,86,395,575),Color.TRANSPARENT,21,Color("d6c98796"))
	_text("重看结局",258,161,40,GOLD,true)
	var y := 362-(completed.size()-1)*35
	for story in completed:
		_button("watch"+str(story),Stories.TITLES[story],Rect2(93,y,330,57))
		y+=70
	_button("back","返回首页",Rect2(104,577,307,53))

func _film() -> void:
	# 影片铺满视口。跳过键和字幕不遮住故事中心，也不露出战斗按钮。
	var skip := Rect2(1093,25,143,44)
	var highlighted := hover=="skip_film"
	slots.append({"id":"skip_film","rect":skip})
	_box(skip,Color("143435dd") if highlighted else Color("0b1a2b97"),21,GOLD if highlighted else Color("fff2d455"))
	_text(_key("Esc  跳过","B  跳过"),skip.get_center().x,54,19,PAPER,true)
	if not guide or guide.current.is_empty():
		return
	var who := Guide.Lines.speaker(guide.current)
	var name_text: String="爷爷" if who==-2 else ("精灵" if who==-1 else C.HEROES[who].name)
	var line: String=Guide.Lines.TEXT[guide.current]
	var left := 600-(art.width(name_text,23)+20+art.width(line,29))*0.5
	_text(name_text,left,698,23,GOLD,false,7)
	_text(line,left+art.width(name_text,23)+20,698,29,Color.WHITE,false,7)

func _choose() -> void:
	_backdrop()
	draw_rect(FRAME,Color("0c2022bf"))
	_text("这次谁去冒险？",600,92,46,PAPER,true,5)
	_text("靠近敌人会自动攻击，按一下就能放大招" if is_expedition else "一路上都用这位家人的武器和大招",600,128,20,MINT,true)
	for i in 4:
		var origin: Vector2 = CARD_POS[i]
		var rect := Rect2(origin,Vector2(470,182))
		var h: Dictionary = C.HEROES[i]
		var is_selected := selection==i
		var is_focused := hover==("hero"+str(i)) or (hover=="" and cursor==i)
		slots.append({"id":"hero"+str(i),"rect":rect})
		art.panel(self,rect,Color("fcf0cc") if is_selected else Color("173e38f7"),19,GOLD if is_focused or is_selected else EDGE,4 if is_focused else 1)
		var color := INK if is_selected else PAPER
		var sub := Color("82572a") if is_selected else GOLD
		var avatar: Actor = portraits[i]
		avatar.is_walking=is_selected
		avatar.stride=fmod(time*1.65,1)
		art.person(self,avatar,origin+Vector2(95 if i==0 else 83,160),141)
		art.item(self,h.icon,origin+Vector2(423,47),45)
		_text(h.name+"    "+(["飞来骨","雪花镖","火球","圆月弯刀"][i] if is_expedition else h.weapon),origin.x+156,origin.y+51,27,color)
		_text(("生命 %d    移速 %d" % [h.hp,h.speed]) if is_expedition else "生命 %d    伤害 %d    %.2f 秒" % [h.hp,h.power,h.gap],origin.x+156,origin.y+86,18,color)
		_text(h.skill+"    "+str(TripPlan.COOLDOWNS[i] if is_expedition else h.cd)+" 秒",origin.x+156,origin.y+120,21,sub)
		_text(["飞来骨折返引雷","冰屑溅射，冻住追兵","火球爆开，点燃一片","推开追兵，撞墙增伤"][i] if is_expedition else h.tip,origin.x+156,origin.y+151,17,color)
	_button("go","出发",Rect2(452,595,296,59),true)
	_button("back","返回",Rect2(42,34,105,43))
	if guide.current!="":
		return
	_text(_key("方向键换人    回车出发    Esc 返回","十字键换人    A 出发    B 返回"),600,701,19,PAPER,true,4)

func _stories() -> void:
	_backdrop()
	draw_rect(FRAME,Color("0a221f9f"))
	if is_expedition:
		_family_story()
		return
	var chosen := int(hover.trim_prefix("story")) if hover.begins_with("story") else mini(cursor,4)
	_box(Rect2(63,71,1074,584),Color("10322ef5"),28)
	_text("今天想帮谁？",277,153,39,GOLD,true)
	Art.figure(self,0,Vector2(272,478+2*sin(time*2.6)),290)
	_text("守望爷爷",273,521,25,PAPER,true)
	_text("沿着镇里的路走，随时能进屋。",273,563,19,MINT,true)
	_text("走到出事的地方，原地帮忙。" if is_expedition else "想学新招，就去守路边的塔。",273,597,19,MINT,true)
	for i in Stories.TITLES.size():
		var box := Rect2(485,100+107*i,616,97)
		var hot := chosen==i and hover!="choose" and (cursor<5 or hover.begins_with("story"))
		slots.append({"id":"story"+str(i),"rect":box})
		_box(box,Color("ffedc3") if hot else Color("204942"),15,GOLD if hot else EDGE)
		var col := INK if hot else PAPER
		var sub := Color("835127") if hot else MINT
		art.item(self,[5,12,6,10,11][i],box.position+Vector2(50,47),56)
		_text(Stories.TITLES[i],580,box.position.y+40,26,col)
		_text(Stories.GOALS[i],580,box.position.y+74,18,sub)
		for j in 5:
			draw_circle(Vector2(991+j*20,box.position.y+31),6,sub if j<=i else Color(sub,0.21))
		_text(("%d 关"%[5,5,6,6,8][i]) if is_expedition else ["轻松","简单","普通","困难","挑战"][i],1031,box.position.y+74,18,sub,true)
	_button("choose","返回",Rect2(-28,14,104,42))
	if guide.current=="":
		_text(_key("上下选故事　回车出发　R 重听","十字键选故事　A 出发　按右摇杆重听"),600,708,20,PAPER,true,4)

func _family_story() -> void:
	_box(Rect2(48,61,1104,615),Color("10322ef7"),26)
	_text(Tale.TITLE,281,142,40,GOLD,true)
	Art.figure(self,0,Vector2(276,373+2*sin(time*2.6)),209)
	_text("雨停了。先去果园帮爷爷，",278,422,21,PAPER,true)
	_text("再接大家一起回家吃团圆饭。",278,458,21,PAPER,true)
	_button("campaign","从头玩完五章",Rect2(109,497,340,66),true)
	_text("沿路能进屋，也能回头找宝箱。",280,612,18,MINT,true)
	draw_line(Vector2(493,101),Vector2(493,631),EDGE,1.5)
	_text("单章重玩",541,123,26,GOLD)
	_text("单章另存，随时能回主线",854,121,18,MINT)
	for i in 5:
		var rect := Rect2(534,150+98*i,570,86)
		var id := "story"+str(i)
		var is_hot := hover==id or hover=="" and cursor==slots.size()
		slots.append({"id":id,"rect":rect})
		_box(rect,PAPER if is_hot else Color("204942"),13,GOLD if is_hot else EDGE)
		var picture := rect.position+Vector2(47,43)
		match i:
			0: Art.objective(self,0,picture,64)
			1: Art.objective(self,1,picture,57)
			2: Art.objective(self,4,picture,63)
			3: Art.festival(self,9,picture+Vector2(0,32),64)
			4: art.item(self,11,picture,56)
		_text("第"+"一二三四五"[i]+"章   "+Tale.TITLES[i],622,rect.position.y+34,23,INK if is_hot else PAPER)
		_text(Tale.GOALS[i],622,rect.position.y+66,18,Color("755123") if is_hot else MINT)
		if i in completed:
			_text("已完成",1046,rect.position.y+35,16,INK if is_hot else GOLD,true)
	_button("choose","返回",Rect2(-28,12,104,42))
	if guide.current=="":
		_text(_key("上下选故事　回车出发","十字键选故事　A 出发"),600,719,19,PAPER,true,4)

static func clock(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds)/60,int(seconds)%60]

func _hint(text: String, center: Vector2, large := false, color := PAPER) -> void:
	var size := 22 if large else 18
	var rect := Rect2(Vector2.ZERO,Vector2(art.width(text,size)+32,43 if large else 35))
	rect.position=center-rect.size/2
	_box(rect,Color("0e302ef0"),14,Color("e8c273bf"))
	art.label(self,text,center+Vector2(0,size*0.35),size,color,true)

func _caption() -> void:
	var message: String=Guide.Lines.TEXT[guide.current]
	var key_text := guide.key(is_pad) if mode=="play" else ""
	var key_width := art.width(key_text,17)+25 if not key_text.is_empty() else 0.0
	var size := 21 if mode=="play" else 19
	var w := art.width(message,size)+90+key_width
	var y := 572.0 if mode=="play" else 706.0
	if mode=="title":
		y=590
	if mode=="play" and game.room_id>=0:
		y=582
	if mode=="save_error":
		y=594
	var center := Vector2(824 if mode=="title" else 600,y)
	var rect := Rect2(center-Vector2(w*0.5,26),Vector2(w,52))
	_box(rect,Color("102d2bf5"),25,Color("f9ce73"))
	var speaker := Guide.Lines.speaker(guide.current)
	if speaker==-2:
		Art.figure(self,0,rect.position+Vector2(30,49),48)
	elif speaker>=0:
		art.person(self,portraits[speaker],rect.position+Vector2(29,48),47)
	else:
		Art.companion(self,rect.position+Vector2(29,24),51)
	_text(message,rect.position.x+62,y+size*0.34,size,PAPER)
	if key_width>0:
		var key_rect := Rect2(rect.end.x-key_width-12,y-16,key_width,32)
		_box(key_rect,GOLD,9,Color.TRANSPARENT)
		_text(key_text,key_rect.get_center().x,y+6,17,INK,true)

func _playing() -> void:
	var f := game.fight
	var run := game.run
	var h := run.hero()
	var g := run.growth
	if f.hero.hurt>0:
		draw_rect(FRAME,Color(1,0,0,f.hero.hurt*0.48))
	_box(Rect2(-46,19,286,91))
	_text(h.name,-28,49,23)
	_text("%d / %d" % [f.hero.hp,f.hero.maximum],37,49,19)
	if run.shields:
		art.item(self,6,Vector2(181,42),28)
		_text(str(run.shields),204,48,17,GOLD)
	_box(Rect2(-28,60,249,12),Color("020f16"),6,Color.TRANSPARENT)
	if f.hero.hp>0:
		_box(Rect2(-27,61,247.0*f.hero.hp/f.hero.maximum,10),Color("ff7661") if f.hero.hp>30 else Color("f5ad42"),4,Color.TRANSPARENT)
	_text("守住 %d 座塔"%g.defended.size(),-28,98,17,GOLD)
	_text("攻击 %d"%f.power(),151,98,17,MINT)
	var place: String = C.HOUSES[game.room_id][0] if game.room_id>=0 else C.ZONES[game.zone][0]
	_text(place,-39,137,18,PAPER,false,4)
	if saved_hint>0:
		_text("已保存",156,137,17,MINT,false,4)
	var subtitle := game.next_hint()
	if game.stage>=0 and not game.is_paused_wave:
		subtitle=C.ZONES[game.stage][3]
		if run.story!=Stories.TRAIN:
			subtitle=["保护果车，绕开贪吃怪","踩金钟，打断鼓声","别让追兵冲过桥","躲开红圈，击退追兵"][run.story]
	elif not f.guard.active() and not game.is_blocked and game.route_length>=125:
		subtitle+="　去"+game.target_name()+"  %d 米"%ceili(game.route_length/100.0)
	if game.stage==11 and not game.is_paused_wave:
		for z in f.enemies:
			if z.kind!="boss":
				continue
			subtitle="躲开冲锋，等它喘气"
			if z.expose>0:
				subtitle="大脚怪在喘气，快反击！"
			elif z.windup>0:
				match z.attack_kind:
					"rush": subtitle="要冲过来了，朝两边闪！"
					"echo": subtitle="再踩一次，别急着回来！"
					_: subtitle="要跺脚了，跑出红圈！"
			_box(Rect2(380,99,440,30),Art.DARK,12)
			_box(Rect2(385,104,430.0*z.hp/z.maximum,20),Color("dc5c4f"),8,Color.TRANSPARENT)
			_text("大脚怪   "+str(z.hp),600,120,17,PAPER,true,3)
	_box(Rect2(370,17,460,76))
	_text(game.objective(),600,48,22,Growth.COLORS[f.guard.kind] if f.guard.active() else GOLD,true)
	_text(subtitle,600,77,18,MINT,true)
	if f.guard.active():
		var guard := f.guard
		_box(Rect2(406,100,388,29),Art.DARK,12)
		_box(Rect2(410,104,380.0*guard.hp/guard.maximum,21),Growth.COLORS[guard.kind],8,Color.TRANSPARENT)
		_text("塔的生命  %d / %d"%[guard.hp,guard.maximum],600,121,17,PAPER,true,4)
	_minimap()
	if game.stage>=0 and not game.is_paused_wave:
		_enemy_direction()
	if guide.current!="":
		_caption()
	var choice := game.interaction()
	var nearby := game.nearby_tower(204)
	if not choice.is_empty():
		var action_text: String = _key("E","A")+"   "+choice.text
		_hint(action_text,Vector2(600,631),true,GOLD)
		var width := art.width(action_text,22)+36
		slots.append({"id":"interact","rect":Rect2(600-width/2.0,607,width,48)})
	elif f.is_aiming:
		_hint(_key("再按 K 释放     Esc 取消","再按 Y 释放     B 取消"),Vector2(600,631),true,GOLD)
	elif nearby>=0:
		var kind := g.kind(nearby)
		_hint(_key("按 J","按 X")+" 打箱子，挑战"+Growth.TITLES[kind]+"　也可以直接走",Vector2(600,630),false,Growth.COLORS[kind])
	elif game.nearby_crate()>=0:
		_hint(_key("J","X")+" 打破木箱，补充体力",Vector2(600,630),false,GOLD)
	elif not f.guard.active() and game.toast_time>0 and (guide.current=="" or f.time>4):
		_hint(game.toast,Vector2(600,630),false,GOLD)
	if guide.practice>0 or guide.current in Guide.INSTRUCTIONS:
		_hint(_key("T 跳过教学","按左摇杆跳过教学"),Vector2(1139,578))
		slots.append({"id":"skip","rect":Rect2(1038,556,202,44)})
	_toolbar()
	if game.transition>0:
		draw_rect(FRAME,Color(0.04,0.12,0.13,game.transition*2.8))

func _toolbar() -> void:
	var f := game.fight
	var h := game.run.hero()
	var row := 690 if OS.has_feature("web") else 705
	for item in [["map",_key("M  全图","视图  全图"),23],["pause",_key("Esc  暂停","菜单  暂停"),160],["repeat",_key("R  重听","右摇杆 重听"),300]]:
		_hint(item[1],Vector2(item[2],row))
		slots.append({"id":item[0],"rect":Rect2(item[2]-65,row-23,130,46)})
	_draw_speaker(Vector2(205,row))
	var left := 664
	_box(Rect2(left,row-36,581,65),Art.DARK,19)
	art.item(self,h.icon,Vector2(left+31,row-3),42)
	_text(_key("J","X")+" "+h.weapon,left+60,row+5,20)
	var count := f.dodge_capacity()-f.spent
	var status := "就绪" if count>0 else "%.1f 秒"%f.recharge
	if f.dodge_capacity()>1 and count>0:
		status="可用 %d 次"%count
	_text(_key("空格","左肩")+" 闪避",left+279,row-5,19,PAPER,true)
	_text(status,left+279,row+18,16,GOLD if count>0 else MINT,true)
	for x in [182,370]:
		draw_line(Vector2(left+x,row-23),Vector2(left+x,row+17),EDGE,1.2)
	var skill: String = _key("K","Y")+" "+h.skill
	if f.cooldown>0:
		skill=_key("K","Y")+"  %.1f 秒"%f.cooldown
	_text(skill,left+474,row+4,20,GOLD if f.cooldown==0 else MINT,true)
	for command in [["fire",0,182],["dodge",182,188],["cast",370,211]]:
		slots.append({"id":command[0],"rect":Rect2(left+command[1],row-36,command[2],65)})

func _draw_speaker(point: Vector2) -> void:
	var p := point+Vector2(28,0)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-9,-3),p+Vector2(-4,-3),p+Vector2(2,-9),p+Vector2(2,9),p+Vector2(-4,3),p+Vector2(-9,3)]),GOLD)
	for i in [7,11]:
		draw_arc(p,i,-0.74,0.74,12,GOLD,1.5,true)
	if is_muted or volumes.voice==0:
		draw_line(p+Vector2(-8,9),p+Vector2(12,-10),Color("ff9872"),2,true)

func _enemy_direction() -> void:
	# 只在视野里已没有守军时指向最近一只，避免战斗中到处都是箭头。
	var pos := game.fight.hero.pos
	var delta := Vector2.INF
	for enemy in game.fight.enemies:
		if enemy.stage!=game.stage or enemy.hp<=0:
			continue
		var to := enemy.pos-pos
		if absf(to.x)<C.OUTDOORS.x*0.46 and absf(to.y)<C.OUTDOORS.y*0.43:
			return
		if to.length_squared()<delta.length_squared():
			delta=to
	if not delta.is_finite():
		return
	var center := FRAME.get_center()
	var v := delta.normalized()
	var target := center+v/maxf(absf(v.x)/517.0,absf(v.y)/206.0)
	var tip := target+v*18
	var base := target-v*4
	draw_circle(target,20,INK)
	draw_colored_polygon(PackedVector2Array([tip,base+v.orthogonal()*11,base-v.orthogonal()*11]),Color("ff8864"))
	_text("追兵",target.x,target.y+42,17,PAPER,true,4)

# 只有尚未打开的红漆宝箱有金星，普通物资另用方点表示。
func _treasure_pin(at: Vector2, radius: float) -> void:
	var extent := radius*(0.96+0.08*sin(time*3.2))
	draw_circle(at,extent*1.12,Color("693327"))
	var points := PackedVector2Array()
	for j in 8:
		points.append(at+Vector2.UP.rotated(j*PI/4)*extent*(1.0 if j%2==0 else 0.4))
	draw_colored_polygon(points,Color("ffda54"))
	draw_circle(at,extent*0.23,Color.WHITE)

func _minimap() -> void:
	if game.room_id>=0:
		if indoor_id!=game.room_id:
			indoor_id=game.room_id
			indoor_map=load("res://art/rooms/room%d.webp"%indoor_id)
		var room := Rect2(1106,20,132,88)
		var unit := room.size/game.fight.map.bounds.size
		_box(room.grow(5))
		draw_texture_rect(indoor_map,room,false,Color("aaa59a"))
		for point in game.guide:
			draw_circle(room.position+point*unit,1.4,GOLD)
		for door in [game.fight.map.front,game.fight.map.side]:
			draw_circle(room.position+door*unit,3.4,MINT)
		draw_circle(room.position+game.target()*unit,4.7,GOLD)
		if game.has_chest():
			_treasure_pin(room.position+game.fight.map.chest*unit,6)
		_dot(room.position+game.fight.hero.pos*unit)
		slots.append({"id":"map","rect":room.grow(5)})
		return
	var p := game.fight.hero.pos
	var rect := Rect2(1062,22,177,118)
	var span := Vector2(188,126)
	var start := (p/C.SCALE-span/2).clamp(Vector2.ZERO,C.MAP_IMAGE-span)
	_box(rect.grow(6),Art.DARK,9)
	var scale_uv := Art.TOWN.get_size()/C.MAP_IMAGE
	draw_texture_rect_region(Art.TOWN,rect,Rect2(start*scale_uv,span*scale_uv))
	var ratio := rect.size/span
	if game.room_id<0:
		for j in range(0,mini(game.guide.size(),115),2):
			var dot := rect.position+(game.guide[j]/C.SCALE-start)*ratio
			if rect.has_point(dot):
				draw_circle(dot,2,Color("ffea72"))
		if not game.guide.is_empty():
			var lead := rect.position+(game.next_point/C.SCALE-start)*ratio
			if rect.has_point(lead):
				draw_circle(lead,4.4,GOLD)
		for z in game.fight.enemies:
			if z.is_awake:
				var pos := rect.position+(z.pos/C.SCALE-start)*ratio
				if rect.has_point(pos):
					draw_circle(pos,3.4,Color("c32425"))
		for id in C.HOUSES.size():
			var pin := rect.position+(C.door(id)/C.SCALE-start)*ratio
			if rect.has_point(pin):
				draw_rect(Rect2(pin-Vector2(4,4),Vector2(8,8)),INK)
				draw_rect(Rect2(pin-Vector2(3,3),Vector2(6,6)),GOLD if id!=17 and not game.run.supplies.has(id) else MINT)
				if game.run.growth.has_sealed_chest(id):
					_treasure_pin((pin+Vector2(6,-6)).clamp(rect.position+Vector2(5,5),rect.end-Vector2(5,5)),5)
	if game.room_id<0:
		for i in game.plan.towers.size():
			var at := rect.position+(game.plan.towers[i]/C.SCALE-start)*ratio
			if rect.has_point(at) and i not in game.run.growth.defended:
				_tower_pin(at,i,6)
		var view := Rect2(rect.position+((p-C.OUTDOORS*0.5)/C.SCALE-start)*ratio,C.OUTDOORS/C.SCALE*ratio)
		draw_rect(view.intersection(rect),Color("ffffdca1"),false,1.2,true)
	_dot(rect.position+(p/C.SCALE-start)*ratio)
	slots.append({"id":"map","rect":rect.grow(6)})

func _tower_pin(at: Vector2, i: int, radius: float) -> void:
	var kind := game.run.growth.kind(i)
	draw_circle(at,radius+2,INK)
	draw_circle(at,radius,Growth.COLORS[kind])
	if radius>=9:
		_text(["生","攻","征"][kind],at.x,at.y+5,14,INK,true)

func _dot(pos: Vector2) -> void:
	draw_circle(pos,10+1.5*sin(time*5),Color("193549"))
	draw_circle(pos,7.5,Color.WHITE)
	draw_circle(pos,5,Color("00ade8"))

func _map() -> void:
	draw_rect(FRAME,Color("0b2527f9"))
	_text("右江河谷",33,49,32,GOLD)
	_text("数字是房屋，金星是补给",240,45,18,MINT)
	for i in 3:
		_text("%s %d 秒"%[Growth.TITLES[i],Growth.SECONDS[i]],491+i*151,45,18,Growth.COLORS[i])
	_text(Stories.TITLES[game.run.story],963,45,22,GOLD)
	_box(TOWN_RECT.grow(5))
	draw_texture_rect(Art.TOWN,TOWN_RECT,false)
	var ratio := TOWN_RECT.size/C.MAP_IMAGE
	var start := TOWN_RECT.position
	var mission := game.mission_index()
	for i in game.plan.routes.size():
		if i!=mission and not game.plan.completed(game.run,i) and game.plan.routes[i].size()>1:
			var track := PackedVector2Array()
			for q in game.plan.routes[i]:
				track.append(start+q/C.SCALE*ratio)
			draw_polyline(track,Color("11322ace"),5,true)
			draw_polyline(track,Color("c2f7d8"),2,true)
	if game.room_id<0 and not game.guide.is_empty():
		var line := PackedVector2Array([start+game.fight.hero.pos/C.SCALE*ratio])
		for j in range(0,game.guide.size(),3):
			line.append(start+game.guide[j]/C.SCALE*ratio)
		line.append(start+game.guide[-1]/C.SCALE*ratio)
		if line.size()>1:
			draw_polyline(line,INK,6,true)
			draw_polyline(line,GOLD,3,true)
	var preview := int(hover.trim_prefix("mark")) if hover.begins_with("mark") else map_id
	if hover.begins_with("tower"):
		preview=TOWER_START+int(hover.trim_prefix("tower"))
	for i in TOWER_START:
		var home := i>=12
		var p := C.door(i-12) if home else C.zone(i)
		if i==10:
			p=C.world(537,655)
		if i==11:
			p=C.world(710,951)
		var pos := start+p/C.SCALE*ratio
		var label := str(i-11) if home else str(C.ZONES[i][0])
		var w := 28 if home else 79
		var box := Rect2(pos-Vector2(w/2.0,14),Vector2(w,28))
		var marked := preview==i
		var done := game.run.supplies.has(i-12) if home else game.run.lights.has(i)
		if i==0: done=game.run.is_key
		if i==9: done=game.run.is_fair
		if i==11: done=game.run.is_boss
		var color := GOLD if home else INK
		if done: color=MINT
		if marked: color=Color("c34727")
		_box(box,color,14 if home else 7,PAPER if marked else Color("513616"))
		_text(label,pos.x,pos.y+6,15,INK if (done or home) and not marked else PAPER,true)
		if home and game.run.growth.has_sealed_chest(i-12):
			_treasure_pin(pos+Vector2(12,-11),7.8)
		slots.append({"id":"mark"+str(i),"rect":box})
	var player := C.door(game.room_id) if game.room_id>=0 else game.fight.hero.pos
	var here := start+player/C.SCALE*ratio
	# 在门口或街区中心时，把蓝点放到标牌边缘，保留编号和金星。
	var marker := here
	for item in slots:
		if not item.id.begins_with("mark") or not item.rect.grow(10).has_point(here):
			continue
		var box: Rect2=item.rect
		marker.y=box.end.y+13 if box.end.y+25<TOWN_RECT.end.y else box.position.y-13
		draw_line(Vector2(here.x,box.end.y if marker.y>here.y else box.position.y),marker,Color.WHITE,3,true)
		break
	_dot(marker)
	_show_towers(start,ratio,marker,preview)
	if preview>=TOWER_START:
		var id := preview-TOWER_START
		var kind := game.run.growth.kind(id)
		var zone := C.nearest_zone(game.plan.towers[id])
		_text(C.ZONES[zone][0],964,99,18,MINT)
		_text(Growth.TITLES[kind],964,139,28,Growth.COLORS[kind])
		_text("守住 %d 秒"%Growth.SECONDS[kind],964,176,19)
		_text(["提高生存能力","加强武器和大招","学会独门招式"][kind],964,202,18)
		var hint := "选这里，让精灵带路"
		if game.fight.guard.active() or game.stage>=0:
			hint="先完成当前战斗"
		_text(hint,964,232,18,GOLD)
	else:
		_location_info(preview)
	_text("这次的任务",964,274,23,GOLD)
	var names: Array=Stories.TASKS[game.run.story]
	for j in names.size():
		var pos := Vector2(972,308+34*j)
		var done := game.plan.completed(game.run,j)
		var color := MINT if done else (GOLD if mission==j else PAPER)
		draw_circle(pos,7,color if done or color==GOLD else Color("466662"))
		_text(names[j],991,pos.y+6,17,color)
	_text("守住  %d / %d 座塔" % [game.run.growth.defended.size(),game.plan.towers.size()],964,531,18,MINT)
	_text("物资  %d / 17" % game.run.supplies.size(),964,559,18)
	_button("follow","跟随任务",Rect2(959,581,186,45))
	_button("play","回到游戏",Rect2(959,636,186,43),true)
	if guide.current=="":
		_text(_key("点「生、攻、征」选塔，或用方向键选好后按回车。J 跟随任务，蓝点是你。","十字键选地点或塔，A 标记路线，X 跟随任务，B 返回。蓝点是你。"),30,715,20)

# 标牌遮住路口时，把塔标挪到最近的空位，用细线连回真实位置。
func _pin_position(p: Vector2, occupied: Array[Rect2]) -> Vector2:
	var bounds := TOWN_RECT.grow(-16)
	for ring in 26:
		var count := maxi(1,ring*6)
		for j in count:
			var q := p+Vector2.DOWN.rotated(j*TAU/count)*ring*9
			if not bounds.has_point(q):
				continue
			var is_free := true
			for box in occupied:
				if box.has_point(q):
					is_free=false
					break
			if is_free:
				return q
	return p

func _show_towers(start: Vector2, ratio: Vector2, player: Vector2, preview: int) -> void:
	if map_positions.is_empty():
		var occupied: Array[Rect2]=[Rect2(player-Vector2(27,27),Vector2(54,54))]
		for i in TOWER_START:
			var box: Rect2=slots[i].rect
			occupied.append(box.grow(17))
			if i>=12 and game.run.growth.has_sealed_chest(i-12):
				occupied.append(Rect2(box.get_center()+Vector2(12,-11)-Vector2(24,24),Vector2(48,48)))
		for id in map_targets:
			if id<TOWER_START:
				continue
			var p := start+game.plan.towers[id-TOWER_START]/C.SCALE*ratio
			var q := _pin_position(p,occupied)
			map_positions[id]=q
			occupied.append(Rect2(q-Vector2(33,33),Vector2(66,66)))
	for id in map_positions:
		var p := start+game.plan.towers[id-TOWER_START]/C.SCALE*ratio
		var q: Vector2=map_positions[id]
		if q!=p:
			draw_line(p,q,INK,3,true)
			draw_line(p,q,GOLD,1.3,true)
			draw_circle(p,2.5,Art.GOLD)
	for id in map_positions:
		var q: Vector2=map_positions[id]
		if preview==id:
			draw_circle(q,17+sin(time*5),PAPER,true,-1,true)
		_tower_pin(q,id-TOWER_START,12)
		slots.append({"id":"tower"+str(id-TOWER_START),"rect":Rect2(q-Vector2(15,15),Vector2(30,30))})

func _location_info(preview: int) -> void:
	var home := preview>=12
	var point: Array = C.HOUSES[preview-12] if home else C.ZONES[preview]
	_text("房屋 "+str(preview-11) if home else "街区",964,99,18,MINT)
	_text(point[0],964,139,28,GOLD)
	var desc: String = point[3]
	if game.run.story!=Stories.TRAIN and not home:
		desc=["喷泉边有不少摊位","苹果树下有果农小屋","绿篱可以挡住追兵","推开车能走近路","草捆能撞倒追兵","踩金钟能打断鼓声","点亮石灯能拿到护盾","打开水闸冲走追兵","从这里过河","摩天轮就在这里","旅店里有热汤","这里能看到电车"][preview]
	if home:
		if preview==29:
			desc="打败大脚怪后，从站台门上车" if game.run.story==Stories.TRAIN else "这里是电车站台"
		else:
			desc=("已拿到" if game.run.supplies.has(preview-12) else "可以找到")+point[3]
	var split := desc.find("，")+1
	if split==0 and desc.length()>11:
		split=ceili(desc.length()/2.0)
	if split>0:
		_text(desc.left(split),964,176,18)
		_text(desc.substr(split),964,201,18)
	else:
		_text(desc,964,176,18)
	if home and preview-12 in Growth.CHESTS:
		if game.run.growth.has_sealed_chest(preview-12):
			_treasure_pin(Vector2(974,225),8)
			_text("宝箱待打开",993,232,18,GOLD)
		else:
			_text("宝箱已打开",964,232,18,MINT)

func _book() -> void:
	if not game:
		_backdrop()
	draw_rect(FRAME,Color("091f23bd"))
	_box(Rect2(55,42,1090,613),Color("123c37fc"),24)
	_box(Rect2(311,58,816,581),Color("fff0cc"),18,GOLD)
	_text("冒险手册",180,111,33,GOLD,true)
	for i in Book.CHAPTERS.size():
		var pos := Rect2(77,143+i*57,211,45)
		slots.append({"id":"chapter"+str(i),"rect":pos})
		if chapter==i or hover=="chapter"+str(i):
			_box(pos,GOLD if chapter==i else Color("2d5c52"),12)
		_text(str(i+1)+"　"+Book.CHAPTERS[i],113,pos.position.y+31,22,INK if chapter==i else PAPER)
	_button("close","返回",Rect2(86,561,190,49))
	_text(Book.HEADINGS[chapter],365,127,35,INK)
	_text("%02d / 07" % (chapter+1),993,124,19,Color("805c3b"))
	var lines: Array = Book.PAD if chapter==1 and is_pad else Book.PAGES[chapter]
	var y := 343
	if chapter in [0,4,6]:
		var width := VALLEY.get_size().x
		draw_texture_rect_region(VALLEY,Rect2(363,160,708,139),Rect2(0,width*0.128,width,width*139/708))
	elif chapter==2:
		for j in portraits.size():
			art.person(self,portraits[j],Vector2(455+164*j,301),C.HERO_HEIGHT[j]*1.4)
	elif chapter==3:
		for i in [1,4,8]:
			_card_art(i,Rect2(436+[1,4,8].find(i)*195,150,132,132))
		y=326
	elif chapter==5:
		for j in 5:
			var enemy := Actor.new(["runner","orange","frog","door","boss"][j],Vector2.ZERO,10,0,0,90)
			art.person(self,enemy,Vector2(450+134*j,278),130 if j==4 else 96)
		y=320
	else:
		y=199
	var spacing := 55 if chapter==1 else (39 if lines.size()>5 else 46)
	for j in lines.size():
		_text(lines[j],365,y+j*spacing,22,INK)
	draw_line(Vector2(365,563),Vector2(1073,563),Color("b49867"),1.5)
	_text(_key("方向键翻页　回车下一页　Esc 返回","十字键翻页　A 下一页　B 返回"),366,603,19,Color("765635"))
	Art.companion(self,Vector2(1037,596),65)

func _settings() -> void:
	if not game:
		_backdrop()
	draw_rect(FRAME,Color("091f23bd"))
	_box(Rect2(275,79,650,568),Color("103530fa"),22)
	_text("声音",600,150,37,GOLD,true)
	var ids := ["voice","music","fx"]
	for j in range(3):
		var y := 216+j*80
		var level: int = volumes[ids[j]]
		_text(["角色配音","背景音乐","游戏音效"][j],323,y+8,21)
		_button("vol_"+ids[j]+"_-","−",Rect2(450,y-24,53,48))
		_box(Rect2(523,y-6,204,12),Color("0b2222"),5,Color.TRANSPARENT)
		if level>0:
			_box(Rect2(523,y-6,level*2.04,12),GOLD if not is_muted else Color("838d7b"),5,Color.TRANSPARENT)
		_text(str(level)+"%",769,y+7,19,MINT,true)
		_button("vol_"+ids[j]+"_+","+",Rect2(824,y-24,53,48))
	_button("mute","打开全部声音" if is_muted else "全部静音",Rect2(433,439,334,48))
	_button("close","返回",Rect2(433,502,334,48),true)
	_text("左右调节音量。关掉声音，文字提示还会保留。",600,603,18,MINT,true)

func _card_art(id: int, rect: Rect2) -> void:
	var index: int = [2,0,1,3][id] if id<4 else id-4
	var cols := 2 if id<4 else 3
	var tex := ELEMENTS if id<4 else GIFTS
	if id>=26:
		tex=TREASURES
		index=id-26
	elif id>=10:
		tex=EXTRAS[(id-10)/4]
		cols=2
		index=(id-10)%4
	var side := tex.get_width()/cols
	var origin := Vector2(index%cols,index/cols)*side
	draw_texture_rect_region(tex,rect,Rect2(origin+Vector2(6,6),Vector2.ONE*(side-12)))

func _cards() -> void:
	var delay := 0.23 if game.fight.guard.result=="defended" else 0.0
	if since<delay:
		_hint("守住啦！",Vector2(600,121),true,GOLD)
		return
	draw_rect(FRAME,Color("081d22cc"))
	var g := game.run.growth
	var source := g.source()
	var kind := Growth.TYPES.find(source)
	var title: String=Growth.TITLES[kind]+"守住啦！"
	var subtitle: String="挑一个"+game.run.hero().name+"的本领，这次冒险一直能用"
	_text(title,600,75,42,GOLD,true,3)
	_text(subtitle,600,117,21,PAPER,true)
	for i in g.choices.size():
		var id: String=g.choices[i]
		var card: Array=Growth.CARDS[id]
		var tag: String=game.run.hero().name+"的"+["生存本领","攻击本领","征服本领"][kind]
		var is_hot := hover=="card"+str(i) or (hover=="" and i==cursor)
		var travel := pow(clampf(1-(since-delay-0.045*i)*5,0,1),3)*14
		var x := 228.0+372*i
		var y := 161.0+travel+(-8 if is_hot else 0)
		var box := Rect2(x-157,y,314,423)
		slots.append({"id":"card"+str(i),"rect":box})
		_box(Rect2(box.position+Vector2(0,8),box.size),Color("041a1faf"),20,Color.TRANSPARENT)
		var edge := Color("ffd470") if is_hot else Color("bd9e61")
		art.panel(self,box,Color("fff1cd") if is_hot else Color("f4e4be"),20,edge,5 if is_hot else 2)
		_box(box.grow(-10),Color.TRANSPARENT,14,Color("b79359"))
		_text(tag,x,y+42,19,Color("684323"),true)
		_card_art(card[5],Rect2(x-98,y+55,196,196))
		_text(card[0],x,y+294,29,INK,true)
		var description: String=card[1]
		var limit := 13
		var cut := mini(limit,description.length())
		if description.length()>limit and description.find("，") in range(5,limit+1):
			cut=description.find("，")+1
		_text(description.left(cut),x,y+331,18,INK,true)
		_text(description.substr(cut),x,y+355,18,INK,true)
		var label := "再强化一次" if g.rank(id)>0 else "学会它"
		_box(Rect2(x-90,y+368,180,34),Color("236050") if is_hot else Color("645138"),11,Color.TRANSPARENT)
		_text(str(i+1)+"　"+label,x,y+392,18,PAPER,true)
	_text(_key("左右选择　回车确认　也可以按 1、2、3　Esc 暂停","十字键选择　A 确认　菜单键暂停"),600,630,20,PAPER,true)
	_button("pause","暂停",Rect2(1107,44,107,44))

func _bag() -> void:
	draw_rect(FRAME,Color("081d22cc"))
	_box(Rect2(36,40,1128,639),Color("103530fb"),20)
	var g := game.run.growth
	_text("我的本领",95,110,37,GOLD)
	_text("%s　守住 %d 座塔　找到 %d 个宝箱"%[game.run.hero().name,g.defended.size(),g.opened.size()],379,106,21,MINT)
	if g.ranks.is_empty():
		_text("打破发光的宝箱，保护好塔，就能学一个新本领！",600,342,24,PAPER,true)
	for i in g.ranks.size():
		var id: String=g.ranks.keys()[i]
		var card: Array=Growth.CARDS[id]
		var x := 88+(i/10)*535
		var y := 172+i%10*47
		_card_art(card[5],Rect2(x,y-28,36,36))
		_text(card[0]+(" ×"+str(g.rank(id)) if g.rank(id)>1 else ""),x+46,y,18,GOLD)
		_text("这次已经用过了" if id.ends_with("_revive") and g.is_revived else card[1],x+174,y,16,PAPER)
	_button("close","返回",Rect2(936,70,158,50))

func _modal() -> void:
	if mode=="replace":
		_backdrop()
	draw_rect(FRAME,Color("081918ae"))
	_box(Rect2(307,64,586,586),Color("0f302ef8"),24)
	if mode=="replace":
		_text("开始新的冒险？",600,208,36,GOLD,true)
		_text("出发后会替换原来的进度，技能也要重新挑。",600,276,21,PAPER,true)
		_button("choose","先返回",Rect2(441,355,318,62))
		_button("start","重新出发",Rect2(441,444,318,62))
		return
	if mode=="save_error":
		_text("这次没存好",600,218,37,GOLD,true)
		_text("冒险已暂停。腾出空间后，可以接着保存。",600,318,21,PAPER,true)
		_button("save_again","重试保存",Rect2(441,406,318,62),true)
		return
	var title := "休息一下" if mode=="pause" else "再试一次"
	_text(title,600,134,39,GOLD,true)
	_text("%s    %s    守住 %d 座塔" % [Stories.TITLES[game.run.story],clock(game.run.elapsed),game.run.growth.defended.size()],600,178,20,MINT,true)
	if mode=="pause":
		_button("play","接着挑奖励" if game.run.growth.pending.size() else "继续",Rect2(387,209,426,51),true)
		_button("map","全镇地图",Rect2(387,273,205,49))
		_button("bag","我的本领",Rect2(608,273,205,49))
		_button("help","怎么玩",Rect2(387,335,205,49))
		_button("options","声音设置",Rect2(608,335,205,49))
		_button("mute","打开声音" if is_muted else "关闭声音",Rect2(387,397,205,49))
		_button("teach","重看教学",Rect2(608,397,205,49))
		_button("home","保存并返回首页",Rect2(387,473,426,55))
		_text("下次从"+("守护塔" if game.run.camp>=0 else C.ZONES[game.run.last][0])+"开始，未打完的战斗重来。",600,572,18,PAPER,true)
		_text("路线和学会的本领都会保留。",600,606,18,MINT,true)
	elif mode=="lost":
		Art.companion(self,Vector2(600,253),114)
		_text("回到"+("守护塔" if game.run.camp>=0 else C.ZONES[game.run.last][0])+"，恢复全部生命。",600,350,23,PAPER,true)
		_text("守住的塔、拿到的物资和学会的本领都还在。",600,391,20,MINT,true)
		_button("retry","继续冒险",Rect2(451,447,298,55),true)
		_button("home","返回首页",Rect2(451,522,298,55))

func _end_card() -> void:
	if game.run.story==Stories.TRAIN:
		_backdrop(ending)
	else:
		# 让前景的家人都站在广场上，右江留在画面右边。
		var width := 1710.0
		draw_texture_rect(VALLEY,Rect2(-72,-87,width,width*VALLEY.get_height()/VALLEY.get_width()),false)
	finale.draw(self,art,game.run.story,game.run.hero_id,since)
	_box(Rect2(48,81,422,588),Color("0c2d2bf2"),27)
	_box(Rect2(59,92,400,566),Color.TRANSPARENT,21,Color("d6c98796"))
	for i in 3:
		var f := smoothstep(0.35*i,0.35*i+0.33,since)
		var p := Vector2(259+(i-1)*47,119+abs(i-1)*6)
		if f>0:
			var size := f*(20-absf(i-1)*5)+5*sin(f*PI)
			finale.star(self,p,size,GOLD)
	_text(Stories.ENDINGS[game.run.story],263,187,39,GOLD,true)
	_text(Stories.FINALES[game.run.story],259,235,21,PAPER,true)
	draw_line(Vector2(117,267),Vector2(401,267),EDGE,1.5)
	_text(game.run.hero().name+"    "+clock(game.run.elapsed),259,328,32,PAPER,true)
	_text("守住 %d 座塔    击败 %d 只" % [game.run.growth.defended.size(),game.run.kills],259,384,22,MINT,true)
	_text("找到 %d 份物资    重试 %d 次" % [game.run.supplies.size(),game.run.retries],259,429,22,MINT,true)
	_button("new","再来一局",Rect2(111,492,296,56),true)
	_button("home","返回首页",Rect2(111,566,296,53))
	_button("repeat",_key("R  重看结局","按右摇杆重看"),Rect2(1013,683,210,48))

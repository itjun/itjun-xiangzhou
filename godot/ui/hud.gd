extends Node2D

const C := preload("res://game/catalog.gd")
const Art := preload("res://ui/art.gd")
const Game := preload("res://game/adventure.gd")
const Actor := preload("res://game/actor.gd")
const Journey := preload("res://game/journey.gd")
const Guide := preload("res://game/guide.gd")
const Book := preload("res://ui/handbook.gd")
const Growth := preload("res://game/growth.gd")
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
const CARD_POS := [Vector2(118,160),Vector2(612,160),Vector2(118,364),Vector2(612,364)]
var art: Art
var game: Game
var mode := "title"
var chapter := 0
var guide: Guide
var volumes := {"voice":95,"music":75,"fx":75}
var since := 0.0
var cover: Texture2D
var saved := {}
var best := {}
var slots := []
var cursor := 0
var selection := 0
var is_pad := false
var is_muted := false
var error := ""
var hover := ""
var map_id := 0
var fade := 0.0
var time := 0.0
var portraits := []
var is_bad_save := false
var saved_hint := 0.0
var ending: Texture2D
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
		map_id=game.goal_id+12 if game.is_home_goal else game.goal_id
	if value=="win" and not ending:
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
		return "mark"+str(map_id)
	if slots.is_empty():
		return ""
	return slots[clampi(cursor,0,slots.size()-1)].id

func navigate(x: int, y: int) -> void:
	hover=""
	if mode=="map":
		map_id=posmod(map_id+x+y*3,30)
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
		"play": _playing()
		"map": _map()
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
	_text("赶上末班车",258,307,25,MINT,true)
	var y := 321
	if not saved.is_empty():
		_button("continue","继续冒险",Rect2(104,y,307,57),true)
		var who: String = C.HEROES[int(saved.hero)].name
		_text(who+"　在"+C.ZONES[int(saved.checkpoint)][0],258,y+84,18,MINT,true)
		y+=93
	_button("new","新的冒险" if not saved.is_empty() else "开始冒险",Rect2(104,y,307,56),saved.is_empty())
	_button("help","怎么玩",Rect2(104,y+68,151,52))
	_button("options","声音",Rect2(265,y+68,146,52))
	if not OS.has_feature("web"):
		_button("quit","退出游戏",Rect2(104,y+130,307,49))
	if not best.is_empty() and best.has("seconds"):
		_text("最快通关  "+clock(best.seconds),258,639,18,GOLD,true)
	else:
		_text("选一位家人，一起去点亮小镇",258,639,17,Color("daecd3"),true)
	var hint := _key("方向键选择    回车确认    F 全屏","十字键选择    A 确认")
	_hint(hint,Vector2(258,706))

func _choose() -> void:
	_backdrop()
	draw_rect(FRAME,Color("0c2022bf"))
	_text("这次谁去冒险？",600,92,46,PAPER,true,5)
	_text("一路上都用这位家人的武器和大招",600,128,20,MINT,true)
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
		_text(h.name+"    "+h.weapon,origin.x+156,origin.y+51,27,color)
		_text("生命 %d    伤害 %d    %.2f 秒" % [h.hp,h.power,h.gap],origin.x+156,origin.y+86,18,color)
		_text(h.skill+"    "+str(h.cd)+" 秒",origin.x+156,origin.y+120,21,sub)
		_text(h.tip,origin.x+156,origin.y+151,17,color)
	_button("go","出发",Rect2(452,595,296,59),true)
	_button("back","返回",Rect2(42,34,105,43))
	if guide.current!="":
		return
	_text(_key("方向键换人    回车出发    Esc 返回","十字键换人    A 出发    B 返回"),600,701,19,PAPER,true,4)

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
	_text("%d 级"%g.level,-28,99,17,GOLD)
	_box(Rect2(19,87,142,7),Color("020f16"),3,Color.TRANSPARENT)
	if g.xp or g.level==Growth.MAX_LEVEL:
		var fraction := 1.0 if g.level==Growth.MAX_LEVEL else float(g.xp)/g.threshold()
		_box(Rect2(19,87,142*fraction,7),MINT,3,Color.TRANSPARENT)
	_text("满级" if g.level==Growth.MAX_LEVEL else "%d/%d" % [g.xp,g.threshold()],194,97,15,MINT,true)
	var place: String = C.HOUSES[game.room_id][0] if game.room_id>=0 else C.ZONES[game.zone][0]
	_text(place,-39,137,18,PAPER,false,4)
	if saved_hint>0:
		_text("已保存",156,137,17,MINT,false,4)
	var subtitle := game.next_hint()
	if game.stage>=0 and not game.is_paused_wave:
		subtitle=C.ZONES[game.stage][3]
	elif not game.is_blocked and game.route_length>=125:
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
	_text(game.objective(),600,48,22,GOLD,true)
	_text(subtitle,600,77,18,MINT,true)
	_minimap()
	if game.stage>=0 and not game.is_paused_wave:
		_enemy_direction()
	if guide.current!="":
		_caption()
	var choice := game.interaction()
	if not choice.is_empty():
		var action_text: String = _key("E","A")+"   "+choice.text
		_hint(action_text,Vector2(600,631),true,GOLD)
		var width := art.width(action_text,22)+36
		slots.append({"id":"interact","rect":Rect2(600-width/2.0,607,width,48)})
	elif f.is_aiming:
		_hint(_key("再按 K 释放     Esc 取消","再按 Y 释放     B 取消"),Vector2(600,631),true,GOLD)
	elif game.toast_time>0 and (guide.current=="" or f.time>4):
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
		var view := Rect2(rect.position+((p-C.OUTDOORS*0.5)/C.SCALE-start)*ratio,C.OUTDOORS/C.SCALE*ratio)
		draw_rect(view.intersection(rect),Color("ffffdca1"),false,1.2,true)
	_dot(rect.position+(p/C.SCALE-start)*ratio)
	slots.append({"id":"map","rect":rect.grow(6)})

func _dot(pos: Vector2) -> void:
	draw_circle(pos,10+1.5*sin(time*5),Color("193549"))
	draw_circle(pos,7.5,Color.WHITE)
	draw_circle(pos,5,Color("00ade8"))

func _map() -> void:
	draw_rect(FRAME,Color("0b2527f9"))
	_text("右江河谷",33,49,32,GOLD)
	_text("数字是房屋，金星标出还没开的宝箱",249,45,18,MINT)
	_box(TOWN_RECT.grow(5))
	draw_texture_rect(Art.TOWN,TOWN_RECT,false)
	var ratio := TOWN_RECT.size/C.MAP_IMAGE
	var start := TOWN_RECT.position
	if game.room_id<0 and not game.guide.is_empty():
		var line := PackedVector2Array([start+game.fight.hero.pos/C.SCALE*ratio])
		for j in range(0,game.guide.size(),3):
			line.append(start+game.guide[j]/C.SCALE*ratio)
		line.append(start+game.guide[-1]/C.SCALE*ratio)
		if line.size()>1:
			draw_polyline(line,INK,6,true)
			draw_polyline(line,GOLD,3,true)
	var preview := int(hover.trim_prefix("mark")) if hover.begins_with("mark") else map_id
	for i in 30:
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
	var home := preview>=12
	var point: Array = C.HOUSES[preview-12] if home else C.ZONES[preview]
	_text("房屋 "+str(preview-11) if home else "街区",964,99,18,MINT)
	_text(point[0],964,139,28,GOLD)
	var desc: String = point[3]
	if home:
		if preview==29:
			desc="打败大脚怪后，从站台门上车"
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
	_text("点亮小镇",964,274,23,GOLD)
	var names := ["金钥匙","双风车田","钟楼高台","双轮工坊","星灯乐园","大脚怪"]
	var found := [game.run.is_key,game.run.lights.has(4),game.run.lights.has(5),game.run.lights.has(7),game.run.is_fair,game.run.is_boss]
	for j in 6:
		var pos := Vector2(972,308+34*j)
		draw_circle(pos,7,MINT if found[j] else Color("466662"))
		_text(names[j],993,pos.y+6,19,MINT if found[j] else PAPER)
	_text("宝箱  %d / %d" % [game.run.growth.opened.size(),Growth.CHESTS.size()],964,531,18,MINT)
	_text("物资  %d / 17" % game.run.supplies.size(),964,559,18)
	_button("follow","跟随任务",Rect2(959,581,186,45))
	_button("play","回到游戏",Rect2(959,636,186,43),true)
	_text(_key("点击地点，或用方向键选择后按回车。J 跟随任务，蓝点是你。","十字键选择，A 标记路线，X 跟随任务，B 返回。蓝点是你。"),30,715,20)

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
	for j in lines.size():
		_text(lines[j],365,y+j*(55 if chapter==1 else 46),22,INK)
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
		_text(["精灵说话","背景音乐","游戏音效"][j],323,y+8,21)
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
	draw_rect(FRAME,Color("081d22cc"))
	var g := game.run.growth
	var source := g.source()
	var title: String = {"level":"升到 %d 级啦！"%int(g.pending[0].get_slice(":",1)),"station":"电站亮啦！","chest":"宝箱里有什么？"}[source]
	var subtitle: String = {"level":"挑一个新本领，或者让原来的招式更厉害","station":"选一个稀有技能，陪你走完这次冒险","chest":"挑一件喜欢的宝贝带走"}[source]
	if source=="station":
		var station := int(g.pending[0].get_slice(":",1))
		title=C.ZONES[station][0]+"亮啦！"
		if not game.lit_at.has(station):
			title=C.ZONES[station][0]+"的奖励"
			subtitle="这座电站已经亮了，来补选一张稀有技能卡吧"
	_text(title,600,75,42,GOLD,true,3)
	_text(subtitle,600,117,21,PAPER,true)
	for i in g.choices.size():
		var id: String=g.choices[i]
		var card: Array=Growth.CARDS[id]
		var tag: String = "随身道具" if source=="chest" else ("通用强化" if card[3]<0 else game.run.hero().name+"的招式")
		var is_hot := hover=="card"+str(i) or (hover=="" and i==cursor)
		var travel := pow(maxf(0.0,1-(since-0.045*i)*5),3)*36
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
		var label := "稀有技能" if source=="station" else ("第 %d 级"%(g.rank(id)+1) if source=="level" else "拿走它")
		_box(Rect2(x-90,y+368,180,34),Color("236050") if is_hot else Color("645138"),11,Color.TRANSPARENT)
		_text(str(i+1)+"　"+label,x,y+392,18,PAPER,true)
	_text(_key("左右选择　回车确认　也可以按 1、2、3　Esc 暂停","十字键选择　A 确认　菜单键暂停"),600,630,20,PAPER,true)
	if g.pending.size()>1:
		_text("选完这张，还有 %d 次选择" % (g.pending.size()-1),600,661,17,MINT,true)
	_button("pause","暂停",Rect2(1107,44,107,44))

func _bag() -> void:
	draw_rect(FRAME,Color("081d22cc"))
	_box(Rect2(36,40,1128,639),Color("103530fb"),20)
	var g := game.run.growth
	_text("我的本领",95,110,37,GOLD)
	_text("%s　%d 级　找到 %d 个宝箱"%[game.run.hero().name,g.level,g.opened.size()],379,106,21,MINT)
	if g.ranks.is_empty():
		_text("还没有选过奖励。打败三只小僵尸，就能挑第一张啦！",600,342,24,PAPER,true)
	for i in g.ranks.size():
		var id: String=g.ranks.keys()[i]
		var card: Array=Growth.CARDS[id]
		var x := 88+(i/10)*535
		var y := 172+i%10*47
		_card_art(card[5],Rect2(x,y-28,36,36))
		_text(card[0]+(" ×"+str(g.rank(id)) if g.rank(id)>1 else ""),x+46,y,18,GOLD)
		_text("这次已经用过了" if id=="revive" and g.is_revived else card[1],x+174,y,16,PAPER)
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
	_text("用时 %s     击败 %d 只     亮灯 %d / 3" % [clock(game.run.elapsed),game.run.kills,game.run.lights.size()],600,178,20,MINT,true)
	if mode=="pause":
		_button("play","接着挑奖励" if game.run.growth.pending.size() else "继续",Rect2(387,209,426,51),true)
		_button("map","全镇地图",Rect2(387,273,205,49))
		_button("bag","我的本领",Rect2(608,273,205,49))
		_button("help","怎么玩",Rect2(387,335,205,49))
		_button("options","声音设置",Rect2(608,335,205,49))
		_button("mute","打开声音" if is_muted else "关闭声音",Rect2(387,397,205,49))
		_button("teach","重看教学",Rect2(608,397,205,49))
		_button("home","保存并返回首页",Rect2(387,473,426,55))
		_text("下次从"+C.ZONES[game.run.last][0]+"开始，未打完的战斗重来。",600,572,18,PAPER,true)
		_text("等级和本领都会保留。",600,606,18,MINT,true)
	elif mode=="lost":
		Art.companion(self,Vector2(600,253),114)
		_text("回到"+C.ZONES[game.run.last][0]+"，恢复全部生命。",600,350,23,PAPER,true)
		_text("等级、技能、拿到的钥匙和点亮的灯都还在。",600,391,20,MINT,true)
		_button("retry","继续冒险",Rect2(451,447,298,55),true)
		_button("home","返回首页",Rect2(451,522,298,55))

func _end_card() -> void:
	_backdrop(ending)
	_box(Rect2(48,81,422,588),Color("0c2d2bf2"),27)
	_box(Rect2(59,92,400,566),Color.TRANSPARENT,21,Color("d6c98796"))
	_text("赶上末班车了！",263,187,44,GOLD,true)
	_text("全家一起坐上了回家的火车",259,235,21,PAPER,true)
	draw_line(Vector2(117,267),Vector2(401,267),EDGE,1.5)
	_text(game.run.hero().name+"    "+clock(game.run.elapsed),259,328,32,PAPER,true)
	_text("点亮 %d 座电站    击败 %d 只" % [game.run.lights.size(),game.run.kills],259,384,22,MINT,true)
	_text("找到 %d 份物资    重试 %d 次" % [game.run.supplies.size(),game.run.retries],259,429,22,MINT,true)
	_button("new","再来一局",Rect2(111,492,296,56),true)
	_button("home","返回首页",Rect2(111,566,296,53))

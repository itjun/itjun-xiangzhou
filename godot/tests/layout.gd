extends SceneTree

# 窗口验收使用实际像素坐标。UI 和游戏世界分别换算，覆盖 16:9、16:10 和任意窗口。
const Main := preload("res://game/main.gd")
const C := preload("res://game/catalog.gd")
const Journey := preload("res://game/journey.gd")
var app: Main
var checks := 0
var failures := 0
var factor := 1.0
var offset := Vector2.ZERO

func check(is_ok: bool, label: String) -> void:
	checks+=1
	if not is_ok:
		failures+=1
		printerr(root.size," ",label," ",app.hud.mode," ",root.get_final_transform())

func _initialize() -> void:
	call_deferred("run")

func send(point: Vector2) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position=point*factor+offset
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.pressed=true
	root.push_input(mouse,false)
	mouse.pressed=false
	root.push_input(mouse,false)
	await process_frame
	await process_frame

func click(id: String) -> void:
	for slot in app.hud.slots:
		if slot.id==id:
			await send(app.hud.position+slot.rect.get_center())
			return
	check(false,"未生成按钮 "+id)

func click_trip(id: String) -> void:
	for slot in app.trip.slots:
		if slot.id==id:
			await send(app.trip.position+slot.rect.get_center())
			return
	check(false,"找不到冒险按钮 "+id)

func check_trip() -> void:
	await click("venture")
	await click("hero0")
	await click("go")
	await click("campaign")
	check(app.trip.is_series,"点击主线从果园出发")
	check(app.trip.screen()=="setup" and app.trip.slots.all(func(s):return not s.id.begins_with("weapon")),"默认武器不再选装")
	app.trip.seed_text="1022"
	await click_trip("start")
	if app.trip.screen()=="confirm":
		app.trip.since=0.35
		await click_trip("replace")
	check(app.trip.screen()=="walk","直接来到果园")
	var street := app.trip.world
	var point := app.trip.run.outside+Vector2(110,22)
	await send(app.trip.position+(point-street.camera)*street.scale)
	check(app.trip.walk_action=="ground" and not app.trip.move_goal.is_empty() and app.trip.move_goal[-1].distance_to(point)<2,"街上点地偏差小于两个世界单位")
	await click_trip("follow")
	for frame in 300:
		if app.trip.screen()!="walk":
			break
		app.trip.advance(1.0/60,Vector2.ZERO,false,false)
	if not app.trip.run or not app.trip.run.battle:
		check(false,"走进果园战斗")
		return
	var chest := app.trip.run.battle.field.chest
	var world := app.trip.world
	var box := chest-Vector2(0,41)
	await send(app.trip.position+(box-world.camera)*world.scale)
	check(app.trip.walk_action=="box" and not app.trip.move_goal.is_empty(),"实景中点击红箱自动前往")
	await click_trip("map")
	check(app.trip.screen()=="map","全镇位置")
	await click_trip("back")
	await click_trip("pause")
	await click_trip("home")
	check(app.hud.mode=="title" and app.hud.has_trip,"冒险保存回首页")
	if FileAccess.file_exists(app.trip.save_path):
		DirAccess.remove_absolute(app.trip.save_path)
	app._home()
	await process_frame
	await process_frame

func resize(size: Vector2i) -> void:
	root.size=size
	await create_timer(0.36).timeout
	factor=minf(size.x/C.SCREEN.x,size.y/C.SCREEN.y)
	offset=(Vector2(size)-C.SCREEN*factor)/2
	check(root.size==size,"窗口精确尺寸")
	var scale := root.get_final_transform().get_scale()
	check(absf(scale.x-factor)<0.002 and absf(scale.y-factor)<0.002,"等比缩放")
	app._home()
	await process_frame
	await process_frame
	await check_trip()
	await click("guidebook")
	check(app.trip.screen()=="manual","物理像素点击怎么玩")
	await click_trip("back")
	await click("venture")
	await click("hero1")
	check(app.hud.selection==1,"选中爸爸")
	await click("go")
	await click("story4")
	check(app.trip.screen()=="setup" and app.trip.story==4 and app.trip.chosen==1,"爸爸带雪花镖去电车站")
	# 继续校验旧探索世界坐标转换，不让旧流程重新占用菜单。
	app._home()
	var legacy := Journey.new()
	legacy.hero_id=1
	legacy.story=4
	app.begin(legacy)
	app.hud.fade=0
	app.game.transition=0
	# 旧流程改为直接进入，等 HUD 完成首次绘制后才接收点地操作。
	await process_frame
	await process_frame
	check(not app.hud.slots.is_empty(),"旧流程操作区已生成")
	var game := app.game
	var hero := game.fight.hero
	var visible: float=hero.height*app.world.scale.y*factor
	check(hero.kind=="dad" and hero.height==C.HERO_HEIGHT[1],"测量实际站立人物")
	print("Window ",size," canvas ",scale," offset ",offset," standing ",visible," px")
	check(visible/(C.SCREEN.y*factor)>0.095 and visible/(C.SCREEN.y*factor)<0.105,"室外站姿约 10%")
	check(app.world.extent==C.OUTDOORS,"相同室外视野")
	if size.x*9==size.y*16:
		check(offset.is_zero_approx() and app.world.extent*app.world.scale*factor==Vector2(size),"16:9 视野完整，无黑边")
	var end := hero.pos+Vector2(146,0)
	await send((end-app.world.camera)*C.SCREEN/C.OUTDOORS)
	check(not app.goal_walk.is_empty() and app.goal_walk[-1].distance_to(end)<2,"点地偏差小于两个世界单位")
	await click("map")
	check(app.hud.mode=="map","点击小地图")
	await click("mark7")
	check(game.is_marked and game.goal_id==7 and app.hud.mode=="play","点击水车")
	hero.pos=C.door(0)
	app.world.follow(0,true)
	await process_frame
	await process_frame
	await click("interact")
	check(game.room_id==0 and app.world.extent==C.INDOORS,"进果农小屋")
	if game.room_id==0:
		var inside: Vector2=game.fight.map.chest
		await send((inside-app.world.camera)*C.SCREEN/C.INDOORS)
		check(not app.goal_walk.is_empty() and app.goal_walk[-1].distance_to(inside)<2,"室内鼠标与宝箱对齐")
		hero.pos=inside
		game.transition=0
		app.world.follow(0,true)
		await process_frame
		await process_frame
		await click("interact")
		check(app.hud.mode=="play" and game.run.growth.pending.is_empty(),"开箱不选卡")
		game.run.growth.award(0,1)
		app._cards()
		await process_frame
		await process_frame
		check(app.hud.mode=="cards" and game.run.growth.choices.size()==3,"守塔选卡")
		app.card_delay=0
		await click("card2")
		check(app.hud.mode=="play" and game.run.growth.ranks.size()==1,"点第三张牌")
	if FileAccess.file_exists(app.save_path):
		DirAccess.remove_absolute(app.save_path)

func run() -> void:
	await create_timer(1.0).timeout
	print("Native screen ",DisplayServer.screen_get_size())
	root.mode=Window.MODE_WINDOWED
	await create_timer(1.3).timeout
	# 大窗口加上标题栏会被 macOS 压缩，保留完整的 4K 渲染区域。
	root.borderless=true
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_layout")
	var base := temp.get_path_absolute()
	app=Main.new()
	app.is_testing=true
	app.save_path=base+".json"
	app.options_path=base+".options"
	app.best_path=base+".best"
	root.add_child(app)
	app.set_physics_process(false)
	for size in [Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160),Vector2i(1200,750),Vector2i(1376,938)]:
		await resize(size)
	print("Layout: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

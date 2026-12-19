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
	await click("help")
	check(app.hud.mode=="help","物理像素点击怎么玩")
	await click("chapter6")
	check(app.hud.chapter==6,"翻到继续冒险")
	await click("close")
	await click("new")
	await click("hero1")
	check(app.hud.selection==1,"选中爸爸")
	await click("go")
	if app.hud.mode=="replace":
		await click("start")
	if not app.game:
		check(false,"未进入游戏")
		return
	app.hud.fade=0
	app.game.transition=0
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
		check(app.hud.mode=="cards" and game.run.growth.choices.size()==3,"开箱选卡")
		app.card_delay=0
		await click("card2")
		check(app.hud.mode=="play" and game.run.growth.ranks.size()==1,"点第三张牌")
	if FileAccess.file_exists(app.save_path):
		DirAccess.remove_absolute(app.save_path)

func run() -> void:
	await create_timer(1.0).timeout
	root.mode=Window.MODE_WINDOWED
	await create_timer(1.3).timeout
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

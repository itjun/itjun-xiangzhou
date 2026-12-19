extends SceneTree

# 脚本向窗口送键盘、手柄按钮和鼠标事件，所有进度都用新建的临时文件。
const Main := preload("res://game/main.gd")
const C := preload("res://game/catalog.gd")
const Journey := preload("res://game/journey.gd")
var app: Main
var failures := 0
var checks := 0
var captures := ""

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr(label," screen=",app.hud.mode)

func _initialize() -> void:
	call_deferred("run")

func press(code: int, is_pad := false) -> void:
	var ev: InputEvent
	if is_pad:
		ev=InputEventJoypadButton.new()
		ev.button_index=code
	else:
		ev=InputEventKey.new()
		ev.keycode=code
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)
	await process_frame
	await process_frame

func click(at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=app.hud.to_global(at)
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)
	await process_frame
	await process_frame

func wait_ticks(count: int) -> void:
	for i in count:
		await physics_frame

func photo(name: String) -> void:
	if captures.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures.path_join(name+".png"))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		captures=args[0]
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_ui","tmp")
	var prefix := temp.get_path_absolute()
	app=load("res://main.tscn").instantiate()
	app.is_testing=true
	app.save_path=prefix+".json"
	app.best_path=prefix+".best"
	app.options_path=prefix+".options"
	root.add_child(app)
	await wait_ticks(3)
	check(app.hud.mode=="title" and app.hud.saved.is_empty(),"首次开始")
	await photo("title")
	await press(KEY_ENTER)
	check(app.hud.mode=="choose","键盘进入选人")
	await press(JOY_BUTTON_DPAD_DOWN,true)
	check(app.hud.selection==2 and app.hud.is_pad,"手柄选人")
	await press(JOY_BUTTON_DPAD_UP,true)
	await photo("choose")
	await press(JOY_BUTTON_A,true)
	check(app.hud.mode=="play" and app.game!=null,"手柄开始")
	if not app.game:
		quit(1)
		return
	await wait_ticks(25)
	# 这里测原速走路和进出门的时限，另在教学测试中覆盖首次慢动作。
	app.guide.skip(app.game)
	await photo("start")
	await press(JOY_BUTTON_Y,true)
	check(app.game.fight.is_aiming,"Y 预览")
	await press(JOY_BUTTON_B,true)
	check(not app.game.fight.is_aiming and app.game.fight.cooldown==0,"B 取消")
	await press(KEY_K)
	await press(KEY_K)
	check(app.game.fight.skill_time>0,"K 确认")
	await photo("skill")
	await press(JOY_BUTTON_BACK,true)
	check(app.hud.mode=="map","手柄全图")
	var elapsed := app.game.run.elapsed
	await wait_ticks(12)
	check(app.game.run.elapsed==elapsed,"看全图时战斗暂停")
	var names := {}
	for slot in app.hud.slots:
		if slot.id.begins_with("mark"):
			names[slot.id]=true
			check(app.hud.at(slot.rect.get_center())==slot.id,"地图遮挡 "+slot.id)
	check(names.size()==30,"可选的全部点位")
	await photo("map")
	var map_pin := app.hud.TOWN_RECT.position+C.door(0)/C.SCALE*app.hud.TOWN_RECT.size/C.MAP_IMAGE
	await click(map_pin)
	check(app.hud.mode=="play" and app.game.goal_id==0 and app.game.is_home_goal,"点击果农小屋")
	await click(app.hud.to_local(app.world.to_global(C.door(0)-app.world.camera)))
	await wait_ticks(105)

	check(app.game.fight.hero.pos.distance_to(C.door(0))<28,"鼠标行走")
	await photo("door")
	await press(JOY_BUTTON_A,true)
	check(app.game.room_id==0,"手柄进屋")
	await wait_ticks(26)
	await photo("inside")
	await click(Vector2(601,631))
	check(app.game.room_id==-1,"鼠标出门")
	await press(KEY_ESCAPE)
	check(app.hud.mode=="pause","暂停")
	await photo("pause")
	await click(Vector2(484,422))
	check(app.hud.is_muted and Journey.read(app.options_path).get("mute")==true,"声音设置")
	await click(Vector2(600,500))
	check(app.hud.mode=="title" and not app.hud.saved.is_empty(),"保存到首页")
	await photo("continue")
	await press(KEY_DOWN)
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	check(app.hud.mode=="replace","二次确认才覆盖存档")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	await press(KEY_ENTER)
	check(app.hud.mode=="play" and app.game.run.elapsed>0 and app.game.fight.hero.pos==C.orchard_start(),"取消开新局并继续")
	app.game.fight.invulnerable=0
	app.game.fight.hurt(1000)
	await wait_ticks(4)
	check(app.hud.mode=="lost","倒下")
	await photo("lost")
	await press(KEY_ENTER)
	await wait_ticks(24)
	check(app.hud.mode=="play" and app.game.run.retries==1 and app.game.fight.hero.hp==100,"满血重来")
	# 构造已打过首领的检查点，专门核对结算界面。完整战斗由 journey.gd 逐帧走通。
	var final_run := Journey.new()
	final_run.is_key=true
	final_run.lights=[4,5,7]
	final_run.is_fair=true
	final_run.is_boss=true
	final_run.last=11
	app.begin(final_run)
	app.game.fight.hero.pos=C.door(17)
	await wait_ticks(24)
	await press(KEY_E)
	if app.game.room_id==17:
		app.game.fight.hero.pos=app.game.fight.map.side
		await wait_ticks(23)
		await press(KEY_E)
	check(app.hud.mode=="win" and not FileAccess.file_exists(app.save_path),"上车结算并清除本次进度")
	check(Journey.read(app.best_path).has("seconds"),"保存成绩")
	await photo("win")
	for path in [app.best_path,app.options_path,app.save_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("Controls: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

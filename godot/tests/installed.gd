extends SceneTree

# 用安装包的 PCK 分次独立启动。前三次共用新进度，另外两次使用旧档、站前检查点的副本。
# 项目不会打包本脚本。所有控制事件只送到本次创建的测试窗口。
const Main := preload("res://game/main.gd")
const Journey := preload("res://game/journey.gd")
const C := preload("res://game/catalog.gd")
var app: Main
var checks := 0
var failures := 0
var dest := ""
var phase := ""

func _initialize() -> void:
	call_deferred("run")

func check(is_ok: bool,label: String) -> bool:
	checks+=1
	if not is_ok:
		failures+=1
		printerr("FAIL ",label," ",app.hud.mode)
	return is_ok

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)
	await process_frame
	await process_frame

func screenshot(name: String) -> void:
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var shot := root.get_texture().get_image()
	check(shot.save_jpg(dest.path_join(phase+"-"+name+".jpg"),0.96)==OK,"截图 "+name)
	print(name," ",root.mode," ",shot.get_size()," ",app.hud.mode," ",app.guide.current)

func first() -> void:
	if not check(app.hud.saved.is_empty() and not Journey.exists(app.save_path),"空白验收存档"):
		return
	await key(KEY_ENTER)
	await key(KEY_RIGHT)
	check(app.hud.selection==1,"按方向键选爸爸")
	await key(KEY_ENTER)
	if not check(app.game!=null and app.hud.mode=="play","进入果园"):
		return
	check(app.guide.current=="welcome" and app.guide.player.playing and app.guide.player.stream.resource_path.ends_with("welcome.mp3"),"资源包本地人声开始播放")
	check(app.music.tracks.size()==10 and app.music.tracks.valley.playing,"十条分轨已启动")
	await create_timer(0.45).timeout
	await screenshot("orchard")
	await key(KEY_SPACE)
	check(app.game.fight.dodge_count==1,"空格闪避")
	await key(KEY_ESCAPE)
	check(app.hud.mode=="pause","暂停")
	await key(KEY_ESCAPE)
	await create_timer(0.55).timeout
	await key(KEY_K)
	check(app.game.fight.is_aiming,"预览")
	await key(KEY_ESCAPE)
	await key(KEY_M)
	check(app.hud.mode=="map","打开地图")
	await key(KEY_ESCAPE)
	# 在真实的战斗系统中补三只练习目标，命中、掉落、升级和保存走正式流程。
	var f := app.game.fight
	f.enemies.clear()
	for i in 3:
		var target := f.spawn("walker",f.hero.pos+Vector2(80+50*i,6))
		target.delay=9
	app.is_mouse_fire=true
	for i in 540:
		if app.hud.mode!="play":
			break
		await physics_frame
	if not check(app.hud.mode=="cards" and app.game.run.growth.level==2,"击败三只后升级"):
		return
	await screenshot("pending")
	var saved := Journey.read(app.save_path)
	check(saved.growth.choices==app.game.run.growth.choices and saved.growth.pending.size()==1,"选卡中落盘")
	await key(KEY_ESCAPE)
	app._activate("home")
	check(app.hud.mode=="title" and app.hud.saved.growth.choices==saved.growth.choices,"存档回首页")
	await screenshot("saved")

func resume() -> void:
	if not check(not app.hud.saved.is_empty() and app.hud.saved.hero==1,"冷启动识别爸爸"):
		return
	var choices: Array=app.hud.saved.growth.choices
	await key(KEY_ENTER)
	if not check(app.hud.mode=="cards" and app.game.run.growth.choices==choices and choices.size()==3,"同一批卡片"):
		return
	await create_timer(0.54).timeout
	await screenshot("pending")
	await key(KEY_2)
	check(app.hud.mode=="play" and app.game.run.growth.rank(choices[1])==1,"第二张只领一次")
	await key(KEY_H)
	check(app.hud.mode=="help","冒险手册")
	await screenshot("book")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	app._activate("home")
	check(app.hud.saved.growth.pending.is_empty(),"落盘后没有待选牌")

func finish() -> void:
	if not check(not app.hud.saved.is_empty() and app.hud.saved.growth.pending.is_empty(),"再次冷启动"):
		return
	await key(KEY_ENTER)
	check(app.hud.mode=="play" and app.game.run.growth.ranks.size()==1 and app.game.run.growth.level==2,"保留技能不重抽")
	check(app.guide.current=="resume" and app.guide.player.playing,"继续冒险欢迎语音")
	await create_timer(0.41).timeout
	await screenshot("resume")
	await key(KEY_F)
	await create_timer(1.45).timeout
	check(root.mode==Window.MODE_FULLSCREEN,"F 再次全屏")
	await screenshot("fullscreen")

func legacy() -> void:
	if not check(app.hud.saved.get("version")==1,"首页识别旧档，尚未升级"):
		return
	var original := FileAccess.get_file_as_bytes(app.save_path)
	var lights: Array=app.hud.saved.lights.map(func(id): return int(id))
	var before: int=app.hud.saved.kills
	await key(KEY_ENTER)
	if not check(app.hud.mode=="cards" and app.game.run.growth.pending.size()==lights.size(),"按原点亮顺序补领"):
		return
	check(FileAccess.get_file_as_bytes(app.save_path+".bak")==original,"旧进度有逐字节备份")
	for i in lights.size():
		await create_timer(0.51).timeout
		if not check(app.game.run.growth.pending.front()=="station:"+str(int(lights[i])),"补领来自对应电站"):
			return
		await screenshot("station-"+str(i+1))
		await key(KEY_1+i)
	var progress := app.game.run
	check(app.hud.mode=="play" and progress.growth.pending.is_empty() and progress.growth.ranks.size()==lights.size(),"补领一次")
	check(progress.lights==lights,"点亮顺序与旧档一致")
	check(progress.kills==before,"保留原有击败数")
	check(app.game.goal_id==9,"下一站是乐园")
	await key(KEY_ESCAPE)
	app._activate("home")
	await process_frame
	await process_frame
	check(app.hud.mode=="title" and app.hud.saved.growth.pending.is_empty(),"补领后回首页")
	await key(KEY_ENTER)
	check(app.hud.mode=="play" and app.game.run.growth.ranks==progress.growth.ranks,"重新继续不再补发")
	await screenshot("continued")

func walk(point: Vector2, action: String) -> bool:
	var game := app.game
	app.goal_walk=game.fight.map.path(game.fight.hero.pos,point)
	for i in 480:
		if game.transition==0 and game.interaction().get("action")==action:
			app.goal_walk.clear()
			return true
		await physics_frame
	return check(false,"没有走到 "+action)

func arrival() -> void:
	if not check(app.hud.saved.get("boss",false),"已击败首领的检查点"):
		return
	await key(KEY_ENTER)
	if not check(app.hud.mode=="play" and app.game.run.is_boss,"继续车站冒险"):
		return
	if not await walk(C.door(17),"enter"):
		return
	await screenshot("station")
	await key(KEY_E)
	if not check(app.game.room_id==17,"走进候车大厅"):
		return
	if not await walk(app.game.fight.map.side,"win"):
		return
	await screenshot("platform")
	await key(KEY_E)
	check(app.game.run.is_won and app.hud.mode=="win","登车通关")
	check(not Journey.exists(app.save_path) and Journey.read(app.best_path).get("seconds",0)>0,"通关只清本次进度，留下用时")
	check(app.guide.current=="win" and app.guide.player.playing,"离线结局配音")
	await screenshot("ending")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]) or args[1] not in ["first","resume","finish","legacy","arrival"]:
		quit(1)
		return
	dest=args[0]
	phase=args[1]
	app=load("res://main.tscn").instantiate()
	var prefix := phase if phase in ["legacy","arrival"] else "test"
	app.save_path=dest.path_join(prefix+"-valley.json")
	app.best_path=dest.path_join(prefix+"-best.json")
	app.options_path=dest.path_join(prefix+"-options.json")
	root.add_child(app)
	await create_timer(1.45).timeout
	print("version ",ProjectSettings.get_setting("application/config/version")," screen ",DisplayServer.screen_get_size()," GPU ",RenderingServer.get_video_adapter_name())
	check(app.hud.mode=="title" and root.mode==Window.MODE_FULLSCREEN,"默认全屏")
	await screenshot("title")
	await key(KEY_F)
	await create_timer(1.48).timeout
	check(root.mode==Window.MODE_WINDOWED,"F 返回窗口")
	await screenshot("window")
	match phase:
		"first": await first()
		"resume": await resume()
		"finish": await finish()
		"legacy": await legacy()
		"arrival": await arrival()
	print("Installed ",phase,": ",checks," checks, ",failures," failures")
	app.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)

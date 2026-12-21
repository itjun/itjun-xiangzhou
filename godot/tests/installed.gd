extends SceneTree

# 用安装包的 PCK 分次独立启动。前三次共用新进度，其他验收使用相互独立的临时存档。
# 项目不会打包本脚本。所有控制事件只送到本次创建的测试窗口。
const Main := preload("res://game/main.gd")
const Journey := preload("res://game/journey.gd")
const C := preload("res://game/catalog.gd")
var app: Main
var checks := 0
var failures := 0
var dest := ""
var phase := ""
var is_headless := DisplayServer.get_name()=="headless"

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
	if is_headless:
		return
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var shot := root.get_texture().get_image()
	check(shot.save_jpg(dest.path_join(phase+"-"+name+".jpg"),0.96)==OK,"截图 "+name)
	print(name," ",root.mode," ",shot.get_size()," ",app.hud.mode," ",app.guide.current)

func first() -> void:
	if not check(app.hud.selected()=="venture" and not Journey.exists(app.trip.save_path),"空白合并版存档"):
		return
	await key(KEY_ENTER)
	await key(KEY_RIGHT)
	check(app.hud.selection==1 and app.guide.current=="choose1","选择爸爸")
	await key(KEY_ENTER)
	await screenshot("stories")
	await key(KEY_ENTER)
	if not check(app.trip.screen()=="setup" and app.trip.is_family,"默认亲子模式"):
		return
	for code in [KEY_1,KEY_0,KEY_2,KEY_2]:
		await key(code)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	if not check(app.trip.screen()=="walk","从果园外出发"):
		return
	await key(KEY_ENTER)
	for frame in 720:
		if app.trip.screen()=="fight" and app.trip.run.battle.total_damage>0:
			break
		await physics_frame
	if not check(app.trip.screen()=="fight" and app.trip.run.battle.total_damage>0,"爸爸走到果园自动攻击"):
		return
	check(app.trip.run.kit.weapon==2 and app.trip.run.seed_value==1022,"雪花镖和种子")
	await key(KEY_K)
	check(app.trip.run.battle.cooldown>0,"单次按键释放大招")
	await screenshot("orchard")
	await key(KEY_ESCAPE)
	var state := app.trip.run.snapshot()
	app.trip.act("home")
	check(app.hud.mode=="title" and app.hud.has_trip,"首页显示继续冒险")
	check(Main.Expedition.Progress.unpack(Journey.read(app.trip.save_path))==state,"逐字段检查战斗进度落盘")
	check(not Journey.exists(app.save_path),"不碰旧存档")

func resume() -> void:
	if not check(app.hud.selected()=="carry","冷启动识别冒险"):
		return
	await key(KEY_ENTER)
	var run := app.trip.run
	if not check(app.trip.screen()=="fight" and run.battle.cooldown>0,"恢复战斗和冷却"):
		return
	await key(KEY_M)
	await screenshot("valley")
	await key(KEY_ESCAPE)
	for frame in 60*75:
		if run.phase!="fight":
			break
		if run.battle.is_cleared and app.trip.walk_action=="":
			app.trip.act("follow")
		elif frame%90==0 and Main.Expedition.Battle.Weapons.can_cast(run.battle):
			await key(KEY_K)
		await physics_frame
	if not check(run.phase=="walk" and run.card_sets.size()==3,"清场后街边选本领"):
		return
	await create_timer(1.3).timeout
	await screenshot("cards")
	await key(KEY_2)
	check(run.kit.mastery==1 and run.stage==2 and run.card_sets.is_empty(),"选好继续走")
	await key(KEY_TAB)
	await key(KEY_ESCAPE)
	app.trip.act("home")
	check(app.hud.mode=="title" and app.hud.has_trip,"保存岔路")

func finish() -> void:
	if not check(app.hud.selected()=="carry","再次冷启动"):
		return
	await key(KEY_ENTER)
	var run := app.trip.run
	if not check(run!=null and run.phase=="walk","恢复到果园"):
		return
	check(run.kit.mastery==1 and run.plan.is_tower and run.kit.ranks.size()>0,"保留本领和生存塔方向")
	check(app.guide.current=="resume" and app.guide.player.playing,"继续冒险欢迎语音")
	await key(KEY_ENTER)
	for frame in 600:
		if run.phase=="fight":
			break
		await physics_frame
	check(run.phase=="fight" and run.plan.is_tower,"走到哨塔原地守塔")
	await screenshot("tower")
	if is_headless:
		return
	await key(KEY_F)
	await create_timer(1.45).timeout
	check(root.mode==Window.MODE_FULLSCREEN,"F 再次全屏")
	await screenshot("fullscreen")

func old_first() -> void:
	if not check(app.hud.saved.is_empty() and not Journey.exists(app.save_path),"空白验收存档"):
		return
	app._activate("new")
	await process_frame
	await key(KEY_RIGHT)
	check(app.hud.selection==1,"按方向键选爸爸")
	await create_timer(0.28).timeout
	check(app.guide.player.playing and app.guide.player.stream.resource_path.ends_with("choose1.mp3"),"爸爸介绍自己的武器")
	await key(KEY_ENTER)
	await create_timer(0.35).timeout
	check(app.hud.mode=="stories" and app.guide.current=="keeper","进入爷爷的故事选择")
	check(app.guide.player.playing and app.guide.player.stream.resource_path.ends_with("keeper.mp3"),"爷爷的介绍已开始播放")
	await screenshot("stories")
	for i in 4:
		await key(KEY_DOWN)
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
	# 在真实的战斗系统中补三只练习目标，命中、掉落、守塔和保存走正式流程。
	var f := app.game.fight
	f.enemies.clear()
	for i in 3:
		var target := f.spawn("walker",f.hero.pos+Vector2(80+50*i,6))
		target.delay=9
	app.is_mouse_fire=true
	for i in 540:
		if app.game.run.kills>=3 or app.hud.mode!="play":
			break
		await physics_frame
	if not check(app.hud.mode=="play" and app.game.run.kills>=3 and app.game.run.growth.pending.is_empty(),"打怪不会弹卡"):
		return
	app.is_mouse_fire=false
	app.goal_walk=f.map.path(f.hero.pos,app.game.plan.towers[0])
	for i in 600:
		if app.game.nearby_tower(105)==0:
			break
		await physics_frame
	app.goal_walk.clear()
	await screenshot("box")
	await key(KEY_J)
	if not check(f.guard.active(),"按 J 开始挑战生存塔"):
		return
	app.is_mouse_fire=true
	await create_timer(0.35).timeout
	check(app.guide.current=="life" and app.guide.player.playing and app.guide.player.stream.resource_path.ends_with("life.mp3"),"升塔时播放精灵的二十秒提示")
	await create_timer(2.0).timeout
	await screenshot("guard")
	for i in 1750:
		if app.hud.mode!="play":
			break
		if f.cooldown<=0 and f.enemies.size()>2:
			await key(KEY_K)
			await key(KEY_K)
		await physics_frame
	if not check(app.hud.mode=="cards" and app.game.run.growth.defended==[0],"守满二十秒后选卡"):
		return
	await create_timer(0.45).timeout
	check(app.guide.current=="defended" and app.guide.player.playing and app.guide.player.stream.resource_path.ends_with("defended.mp3"),"守住后播放选卡引导")
	await screenshot("pending")
	var saved := Journey.read(app.save_path)
	check(saved.growth.choices==app.game.run.growth.choices and saved.growth.pending.size()==1,"选卡中落盘")
	await key(KEY_ESCAPE)
	app._activate("home")
	app.hud.saved=Journey.read(app.save_path)
	check(app.hud.mode=="title" and app.hud.saved.growth.choices==saved.growth.choices,"存档回首页")
	await screenshot("saved")

func old_resume() -> void:
	if not check(not app.hud.saved.is_empty() and app.hud.saved.hero==1,"冷启动识别爸爸"):
		return
	var choices: Array=app.hud.saved.growth.choices
	app._activate("continue")
	await process_frame
	if not check(app.hud.mode=="cards" and app.game.run.growth.choices==choices and choices.size()==3,"同一批卡片"):
		return
	await create_timer(0.54).timeout
	await screenshot("pending")
	await key(KEY_2)
	check(app.hud.mode=="play" and app.game.run.growth.rank(choices[1])==1,"第二张只领一次")
	check(app.guide.current=="learn1" and app.guide.player.playing and app.guide.player.stream.resource_path.ends_with("learn1.mp3"),"爸爸亲自说出学会招式的台词")
	await key(KEY_H)
	check(app.hud.mode=="help","冒险手册")
	await screenshot("book")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	app._activate("home")
	app.hud.saved=Journey.read(app.save_path)
	check(app.hud.saved.growth.pending.is_empty(),"落盘后没有待选牌")

func old_finish() -> void:
	if not check(not app.hud.saved.is_empty() and app.hud.saved.growth.pending.is_empty(),"再次冷启动"):
		return
	app._activate("continue")
	await process_frame
	check(app.hud.mode=="play" and app.game.run.growth.ranks.size()==1 and app.game.run.growth.defended==[0],"保留技能不重抽")
	check(app.guide.current=="resume" and app.guide.player.playing,"继续冒险欢迎语音")
	await create_timer(0.41).timeout
	await screenshot("resume")
	await key(KEY_F)
	await create_timer(1.45).timeout
	check(root.mode==Window.MODE_FULLSCREEN,"F 再次全屏")
	await screenshot("fullscreen")

func legacy() -> void:
	if not check(int(app.hud.saved.get("version",0)) in [1,2],"首页识别旧档，尚未升级"):
		return
	var original := FileAccess.get_file_as_bytes(app.save_path)
	var lights: Array=app.hud.saved.lights.map(func(id): return int(id))
	var before: int=app.hud.saved.kills
	app._activate("continue")
	await process_frame
	check(FileAccess.get_file_as_bytes(app.save_path+".bak")==original,"旧进度有逐字节备份")
	var progress := app.game.run
	check(app.hud.mode=="play" and progress.growth.pending.is_empty() and progress.growth.ranks.is_empty(),"旧版发卡渠道全部关闭")
	check(progress.lights==lights,"点亮顺序与旧档一致")
	check(progress.kills==before,"保留原有击败数")
	check(app.game.goal_id in progress.targets(),"恢复当前任务")
	await key(KEY_ESCAPE)
	app._activate("home")
	app.hud.saved=Journey.read(app.save_path)
	await process_frame
	await process_frame
	check(app.hud.mode=="title" and app.hud.saved.growth.pending.is_empty(),"旧档回首页")
	app._activate("continue")
	await process_frame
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
	app._activate("continue")
	await process_frame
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
	check(app.game.run.is_won and app.hud.mode=="film" and app.film.story==4,"登车后播放全家乘车视频")
	await create_timer(1.3).timeout
	check(not Journey.exists(app.save_path) and Journey.read(app.best_path).get("seconds",0)>0,"通关只清本次进度，留下用时")
	check(app.guide.current=="win" and app.guide.player.playing,"离线结局配音")
	await screenshot("ride")
	await key(KEY_ESCAPE)
	check(app.hud.mode=="win" and not app.film.is_playing(),"结束短片后登车结算")
	await screenshot("ending")

# 记录游戏自己的混音总线，不采集麦克风。每次用全新的虚拟进度走结算。
func films() -> void:
	var capture := AudioEffectCapture.new()
	capture.buffer_length=17
	var effect := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,capture)
	for i in 5:
		var j := Journey.new()
		j.story=i
		j.hero_id=i%4
		j.elapsed=136+i
		app.begin(j)
		j.is_won=true
		app._sync()
		capture.clear_buffer()
		var info: Dictionary=app.film.CLIPS[i]
		var label: String=info.name
		var before := j.snapshot()
		var record := FileAccess.get_file_as_bytes(app.best_path)
		if not check(app.hud.mode=="film" and app.film.is_playing(),label+" 先播放过场"):
			break
		check(app.film.audio_track==1 and not app.world.visible,label+" 只播放动作音轨，隐藏战斗")
		check(app.film.song.playing and not app.film.song.stream.loop and app.film.song.stream.resource_path.ends_with(label+".ogg"),label+" 独立配乐")
		var last := 0.0
		var seen := []
		var shots := []
		var started := Time.get_ticks_msec()
		var offset := 0.0
		while app.hud.mode=="film" and Time.get_ticks_msec()-started<22000:
			await process_frame
			if app.hud.mode!="film":
				break
			last=app.film.stream_position
			if app.guide.player.playing and app.guide.current not in seen:
				var id := app.guide.current
				var k := seen.size()
				check(k<info.lines.size() and id==info.lines[k][1] and absf(last-info.lines[k][0])<0.20,label+" 台词对齐 "+id)
				check(app.guide.player.stream.resource_path.ends_with("/"+id+".mp3"),label+" 离线人声 "+id)
				seen.append(id)
			if last>0.8 and last<info.seconds-0.5 and app.film.song.playing:
				offset=maxf(offset,absf(last-app.film.song.get_playback_position()))
			if shots.size()<3 and last>1.65+shots.size()*4.7:
				var frame := app.film.get_video_texture().get_image()
				check(frame!=null and frame.get_size()==Vector2i(1792,1008),label+" 解码画幅")
				if frame:
					frame.resize(32,18,Image.INTERPOLATE_LANCZOS)
					check(frame.get_pixel(16,9).v>0.07 and hash(frame.get_data()) not in shots,label+" 画面更新")
					shots.append(hash(frame.get_data()))
				await screenshot(label+str(shots.size()))
		var sound := capture.get_buffer(capture.get_frames_available())
		var peak := 0.0
		var energy := 0.0
		for pair in sound:
			peak=maxf(peak,maxf(absf(pair.x),absf(pair.y)))
			energy+=pair.length_squared()
		var length := float(sound.size())/AudioServer.get_mix_rate()
		var rms := sqrt(energy/maxf(1,2*sound.size()))
		print(label," frames ",shots.size()," elapsed ",last," voice ",seen," audio ",length," peak ",peak," rms ",rms," music delta ",offset)
		check(length>info.seconds-0.6 and rms>0.021 and peak<1.0 and capture.get_discarded_frames()==0,label+" 混音连续且不削波")
		check(last>info.seconds-0.26 and shots.size()==3 and seen.size()==2 and offset<0.3,label+" 完整播放")
		check(app.hud.mode=="win" and app.film.stream==null and not app.film.song.playing and not app.guide.player.playing,label+" 自然结束后收声结算")
		await screenshot(label+"-score")
		await key(KEY_R)
		await create_timer(0.59).timeout
		check(app.hud.mode=="film" and app.film.stream_position<1.1 and app.film.song.playing,label+" 重看从头播放")
		await key(KEY_ESCAPE)
		check(app.hud.mode=="win" and not app.guide.player.playing and not app.film.song.playing and not app.film.visible,label+" 跳过无残音")
		check(j.snapshot()==before and FileAccess.get_file_as_bytes(app.best_path)==record,label+" 只记一次成绩")
		app._home()
	if app.hud.mode=="title" and 3 in app.hud.completed:
		await archive_audio(capture)
	AudioServer.remove_bus_effect(0,effect)

func archive_audio(capture: AudioEffectCapture) -> void:
	app._activate("archive")
	await screenshot("archive")
	app._activate("watch3")
	await create_timer(1.78).timeout
	check(app.guide.current=="ending3" and app.guide.player.playing and app.film.duck<0.35,"爷爷说话时压低伴奏")
	app._notification(Main.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var position := app.film.stream_position
	await create_timer(0.45).timeout
	check(app.film.paused and app.guide.player.stream_paused and app.film.song.stream_paused and is_equal_approx(position,app.film.stream_position),"失焦音画共同暂停")
	app._notification(Main.NOTIFICATION_APPLICATION_FOCUS_IN)
	await create_timer(0.45).timeout
	check(app.film.stream_position>position+0.2 and app.film.song.playing and app.guide.player.playing,"返回后音画继续")
	await key(KEY_ESCAPE)
	check(app.hud.mode=="archive","重播后回到故事列表")
	app.hud.is_muted=true
	app._volume()
	app._activate("watch3")
	await create_timer(0.36).timeout
	capture.clear_buffer()
	await create_timer(1.48).timeout
	var sound := capture.get_buffer(capture.get_frames_available())
	var peak := 0.0
	for pair in sound:
		peak=maxf(peak,pair.length())
	check(sound.size()>20000 and peak<0.001 and app.guide.current=="ending3" and not app.guide.player.playing,"静音看片仍有字幕，总线没有人声、动作声和伴奏")
	await key(KEY_ESCAPE)
	app.hud.is_muted=false
	app._volume()
	await key(KEY_ESCAPE)
	check(app.hud.mode=="title","回到首页")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]) or args[1] not in ["first","resume","finish","legacy","arrival","films","old_first","old_resume","old_finish"]:
		quit(1)
		return
	dest=args[0]
	phase=args[1]
	app=load("res://main.tscn").instantiate()
	var prefix := phase if phase in ["legacy","arrival","films"] else ("old" if phase.begins_with("old_") else "test")
	app.save_path=dest.path_join(prefix+"-valley.json")
	app.best_path=dest.path_join(prefix+"-best.json")
	app.options_path=dest.path_join(prefix+"-options.json")
	root.add_child(app)
	await create_timer(1.45).timeout
	print("version ",ProjectSettings.get_setting("application/config/version")," screen ",DisplayServer.screen_get_size()," GPU ",RenderingServer.get_video_adapter_name())
	check(app.hud.mode=="title","启动显示标题")
	if not is_headless:
		check(root.mode==Window.MODE_FULLSCREEN,"默认全屏")
		await screenshot("title")
		await key(KEY_F)
		await create_timer(1.48).timeout
		check(root.mode==Window.MODE_WINDOWED,"F 返回窗口")
		await screenshot("window")
	if phase.begins_with("old_") or phase in ["legacy","arrival"]:
		app.hud.saved=Journey.read(app.save_path)
	match phase:
		"old_first": await old_first()
		"old_resume": await old_resume()
		"old_finish": await old_finish()
		"first": await first()
		"resume": await resume()
		"finish": await finish()
		"legacy": await legacy()
		"arrival": await arrival()
		"films": await films()
	print("Installed ",phase,": ",checks," checks, ",failures," failures")
	app.queue_free()
	await create_timer(0.4).timeout
	quit(1 if failures else 0)

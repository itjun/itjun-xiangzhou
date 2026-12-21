extends SceneTree

# 需要真实 GPU。按实际经过的时间记录每个渲染帧，不能在 headless 模式下运行。
const Main := preload("res://game/main.gd")
const C := preload("res://game/catalog.gd")
const Journey := preload("res://game/journey.gd")
const MIX := ["runner","walker","orange","pot","drum","frog","door"]
var app: Main
var dest: String
var duration := 60.0
var is_forced := false
var cycle := 0
var switches := 0
var resumed := 0
var errors := 0
var target := 0
var next_roll := 0.0
var next_room := 0.0
var stamp := 0
var physics_us := 0
var draw_us := 0
var render_us := 0
var process_us := 0
var viewport_rid: RID

func _physics_start() -> void:
	if stamp==0:
		stamp=Time.get_ticks_usec()

func _frame_start() -> void:
	process_us=Time.get_ticks_usec()
	physics_us=process_us-stamp if stamp>0 else 0
	stamp=0

func _before_draw() -> void:
	draw_us=Time.get_ticks_usec()

func _after_draw() -> void:
	render_us=Time.get_ticks_usec()-draw_us
	draw_us-=process_us

func _initialize() -> void:
	call_deferred("run")

func start(id: int, segment: String) -> void:
	var j := Journey.new()
	j.hero_id=id
	j.growth.seed_value=789
	if segment=="crowd":
		j.is_key=true
		j.last=0
	app.begin(j)
	app.game.random.seed=1234
	app.game.fight.rng.seed=2345
	if segment=="crowd":
		app.game.fight.enemies.clear()
		app.game.encountered[0]=true
		app.game.ambush_delay=duration+10
	app.hud.fade=0
	app.game.transition=0
	switches=0
	resumed=0
	var sprint := InputEventKey.new()
	sprint.keycode=KEY_SHIFT
	sprint.pressed=segment=="route"
	Input.parse_input_event(sprint)
	target=0
	next_roll=0
	next_room=0

func play(segment: String, time: float) -> void:
	var game := app.game
	var f := game.fight
	if app.hud.mode=="cards":
		app._take(game.run.growth.defended.size()%3)
		return
	if app.hud.mode=="pause":
		resumed+=1
		app._activate("play")
	if segment=="door":
		# 走近果农小屋，走正式的键盘互动和进出门冷却。与下方跨区瞬移的压力测试分开统计。
		if game.room_id<0 and f.hero.pos.distance_to(C.door(0))>36:
			if app.goal_walk.is_empty():
				app.goal_walk=f.map.path(f.hero.pos,C.door(0))
		elif time>=next_room and game.transition<=0:
			var previous := game.room_id
			var event := InputEventKey.new()
			event.keycode=KEY_E
			event.pressed=true
			root.push_input(event,true)
			event.pressed=false
			root.push_input(event,true)
			if game.room_id!=previous:
				switches+=1
			else:
				printerr("E 没有完成进出门 ",previous," ",game.interaction())
				errors+=1
			next_room=time+0.78
		return
	if segment=="rooms":
		if time>=next_room:
			var id := -1 if game.room_id>=0 else (switches/2)%18
			if id>=0:
				f.hero.pos=C.door(id)
			game._switch_space(id,false)
			f.enemies.clear()
			game._refresh_route(0)
			app.world.follow(0,true)
			next_room=time+0.23
			switches+=1
		return
	app.is_mouse_fire=true
	if segment=="route":
		app.is_mouse_fire=f.enemies.any(func(z):return z.is_awake and z.pos.distance_to(f.hero.pos)<f.reach())
		if app.goal_walk.is_empty():
			var goal := C.zone(0) if target%2==0 else C.orchard_start()
			if f.hero.pos.distance_to(goal)<85:
				target+=1
				print("reached ",goal," in ",time," s")
				goal=C.zone(0) if target%2==0 else C.orchard_start()
			app.goal_walk=f.map.path(f.hero.pos,goal)
	elif segment=="crowd":
		# 固定敌群密度和补血只用于测帧，实际敌人 AI、攻击、命中和卡片结算照常运行。
		f.hero.hp=f.hero.maximum
		while f.enemies.size()<24:
			var offset := Vector2(370+cycle%4*42,0).rotated(cycle*2.4)
			f.spawn(MIX[cycle%MIX.size()],C.zone(0)+offset)
			cycle+=1
		if time>=next_roll:
			f.dodge(f.hero.pos.direction_to(C.zone(0)+Vector2(195,0).rotated(time)))
			next_roll=time+2.2
	if f.cooldown==0 and f.enemies.any(func(z):return z.is_awake and z.pos.distance_to(f.hero.pos)<460):
		app._activate("cast")

func sample(segment: String, seconds: float) -> void:
	start(2 if segment=="crowd" else 1,segment)
	for i in 16:
		play(segment,0)
		if is_forced:
			RenderingServer.force_draw(false)
		await process_frame
	var frames := Engine.get_frames_drawn()
	var begin := Time.get_ticks_usec()
	var last := begin
	var elapsed := 0.0
	var times: Array[float]=[]
	var monitor := PackedStringArray()
	var over := 0
	var positions := PackedStringArray()
	var second := 0
	var renders := 0
	while elapsed<seconds:
		var before := switches
		var start_input := Time.get_ticks_usec()
		play(segment,elapsed)
		var switch_ms := (Time.get_ticks_usec()-start_input)*0.001 if before!=switches else 0.0
		if is_forced:
			RenderingServer.force_draw(false)
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now-last)*0.001
		times.append(ms)
		monitor.append("%.3f,%.3f,%.3f,%.3f,%d,%d,%d,%d,%s,%.3f,%.3f,%d,%d,%.3f"%[ms,draw_us*0.001,physics_us*0.001,render_us*0.001,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),app.game.fight.effects.size(),app.game.fight.enemies.size(),app.hud.mode,
			RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid),
			RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid),int(app.is_focused),app.game.room_id,switch_ms])
		if ms>20:
			over+=1
		elapsed=(now-begin)*0.000001
		last=now
		if elapsed>=second:
			var game := app.game
			renders=Engine.get_frames_drawn()-frames
			positions.append("%d,%d,%.0f,%.0f,%d,%d,%d,%d,%d,%d"%[second,renders,game.fight.hero.pos.x,game.fight.hero.pos.y,game.room_id,game.fight.enemies.size(),game.run.kills,Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),switches])
			second+=1
	renders=Engine.get_frames_drawn()-frames
	var prefix := dest.path_join(segment)
	if segment=="door" and seconds>=8 and switches<4:
		printerr("果农小屋进出次数不够")
		errors+=1
	var file := FileAccess.open(prefix+".csv",FileAccess.WRITE)
	file.store_line("second,drawn,x,y,room,enemies,kills,static_bytes,video_bytes,switches")
	file.store_line("\n".join(positions))
	file.close()
	file=FileAccess.open(prefix+"-frame.csv",FileAccess.WRITE)
	file.store_line("time_ms,process_ms,physics_ms,render_ms,calls,primitives,effects,enemies,mode,viewport_cpu_ms,viewport_gpu_ms,focused,room,switch_ms")
	file.store_line("\n".join(monitor))
	file.close()
	times.sort()
	var count := times.size()
	print("%s %.3fs, %d frames, %d draws (%.2f fps), P50 %.3f ms P95 %.3f ms P99 %.3f ms max %.3f ms, >20ms %d, switches %d, focus returns %d, mode %s"%[segment,elapsed,count,renders,renders/elapsed,times[count/2],times[ceili(count*0.95)-1],times[ceili(count*0.99)-1],times[-1],over,switches,resumed,app.hud.mode])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<4 or not DirAccess.dir_exists_absolute(args[0]) or DisplayServer.get_name()=="headless":
		quit(1)
		return
	dest=args[0]
	duration=float(args[3])
	is_forced="force" in args
	await create_timer(1.0).timeout
	root.mode=Window.MODE_WINDOWED
	await create_timer(1.2).timeout
	var size := Vector2i(int(args[1]),int(args[2]))
	root.size=size
	await create_timer(0.5).timeout
	if root.size!=size:
		printerr("窗口尺寸错误 ",root.size)
		quit(1)
		return
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_perf")
	var base := temp.get_path_absolute()
	app=Main.new()
	app.save_path=base+".json"
	app.best_path=base+".best"
	app.options_path=base+".options"
	root.add_child(app)
	print("PID ",OS.get_process_id()," screen ",DisplayServer.screen_get_size()," GPU ",RenderingServer.get_video_adapter_name()," render ",root.size," force_draw(false) ",is_forced," vsync ",DisplayServer.window_get_vsync_mode())
	viewport_rid=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid,true)
	physics_frame.connect(_physics_start)
	process_frame.connect(_frame_start)
	RenderingServer.frame_pre_draw.connect(_before_draw)
	RenderingServer.frame_post_draw.connect(_after_draw)
	if "transitions" not in args:
		await sample("route",duration)
		await sample("crowd",duration)
	await sample("door",minf(duration,24.0))
	await sample("rooms",minf(duration,28.0))
	for path in [app.save_path,app.best_path,app.options_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	app.queue_free()
	await create_timer(0.45).timeout
	quit(1 if errors else 0)

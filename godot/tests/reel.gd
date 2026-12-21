extends SceneTree

# 录制专用。用游戏自己的界面、物理、渲染和混音，单独的练习场地与临时进度。
# 以 30 fps 运行 Godot Movie Maker，参数选 intro、combat、treasure 或 pilot。
const Main := preload("res://game/main.gd")
const C := preload("res://game/catalog.gd")
const Journey := preload("res://game/journey.gd")
const FPS := 30
var app: Main
var frame := 0
var previous := ""
var errors := 0

# 录制时不受其他窗口切换焦点影响，保留实际音效。
class RecordingGame extends Main:
	func _sound(key: String) -> void:
		is_testing=false
		super._sound(key)
		is_testing=true

func _initialize() -> void:
	call_deferred("run")

func tap(code: int) -> void:
	var key := InputEventKey.new()
	key.keycode=code
	key.pressed=true
	root.push_input(key,true)
	key.pressed=false
	root.push_input(key,true)

func check(is_ok: bool,label: String) -> void:
	if not is_ok:
		errors+=1
		printerr("ERROR: ",frame," ",label)

func wait_frames(count: int) -> void:
	for j in count:
		var state: String=app.hud.mode+" "+app.guide.current
		if state!=previous:
			if app.guide.current!="":
				check(app.guide.player.playing,"字幕出现时人声必须在播放")
			print(frame," ",state," playing=",app.guide.player.playing)
			previous=state
		await process_frame
		frame+=1

func wait_for(cue: String, max_frames: int) -> bool:
	for j in max_frames:
		if app.guide.current==cue or app.hud.mode==cue:
			return true
		await wait_frames(1)
	return false

func intro() -> void:
	await wait_frames(42)
	app._activate("new")
	await wait_frames(108)
	tap(KEY_RIGHT)
	await wait_frames(132)
	tap(KEY_ENTER)
	await wait_frames(1)
	check(app.hud.mode=="stories","爷爷介绍故事")
	await wait_frames(140)
	tap(KEY_ENTER)
	await wait_frames(1)
	check(app.hud.mode=="play","从首页出发")
	var f := app.game.fight
	f.enemies.clear()
	app.game.ambush_delay=44
	app.game.random.seed=434
	f.rng.seed=623
	await wait_frames(213)
	app.goal_walk=f.map.path(f.hero.pos,f.hero.pos+Vector2(-185,0))
	await wait_frames(47)
	var start := f.hero.pos
	var z := f.spawn("walker",start+Vector2(168,0))
	z.delay=0
	check(await wait_for("roll",102),"危险时播报闪避")
	await wait_frames(73)
	tap(KEY_SPACE)
	await wait_frames(97)
	check(f.dodge_count==1,"空格闪避")
	f.spawn("walker",f.hero.pos+Vector2(315,-80))
	f.spawn("walker",f.hero.pos+Vector2(396,20))
	await wait_frames(64)
	tap(KEY_J)
	await wait_frames(72)
	tap(KEY_K)
	await wait_frames(72)
	tap(KEY_K)
	await wait_frames(1)
	app.is_mouse_fire=true
	await wait_frames(165)
	check(app.hud.mode=="play" and app.game.run.growth.pending.is_empty(),"打怪不打断战斗")
	app.is_mouse_fire=false
	app.goal_walk=f.map.path(f.hero.pos,app.game.plan.towers[0]+Vector2(0,40))
	await wait_frames(220)
	app.is_mouse_fire=true
	check(await wait_for("cards",930),"守住生存塔")
	check(await wait_for("defended",180),"介绍选卡")
	await wait_frames(152)
	tap(KEY_1)
	await wait_frames(92)
	check(app.game.run.growth.defended.size()==1 and not app.game.run.growth.ranks.is_empty(),"确认选卡")

func combat(id: int) -> void:
	var progress := Journey.new()
	progress.hero_id=id
	progress.growth.seed_value=283
	progress.growth.is_skipped=true
	progress.last=0
	progress.is_key=true
	app.begin(progress)
	var game := app.game
	var f := game.fight
	game.encountered[0]=true
	game.ambush_delay=16
	game.toast_time=0
	app.guide.stop()
	f.rng.seed=481
	var p := C.zone(0)+Vector2(-90,153)
	f.hero.pos=p
	f.hero.face=Vector2.RIGHT
	f.invulnerable=0
	for offset in [Vector2(240,4),Vector2(268,-82),Vector2(382,23),Vector2(329,133),Vector2(474,-108)]:
		var z := f.spawn("pot",p+offset,-1,true)
		z.delay=12
		z.speed=0
	game._refresh_route(0)
	app.world.follow(0,true)
	await wait_frames(25)
	tap(KEY_J)
	await wait_frames(26)
	tap(KEY_J)
	await wait_frames(37)
	tap(KEY_SPACE)
	await wait_frames(29)
	check(f.dodge_count==1,"专属动作")
	tap(KEY_K)
	await wait_frames(42)
	check(f.is_aiming,"大招预览")
	tap(KEY_K)
	await wait_frames(18)
	check(f.skill_time>0,"大招释放")
	await wait_frames(69)
	print("combat ",progress.hero().name," hp ",f.hero.hp," targets ",f.enemies.size()," defeated ",progress.kills)

func approach(point: Vector2, command: String) -> bool:
	var f := app.game.fight
	app.goal_walk=f.map.path(f.hero.pos,point)
	for i in 180:
		if app.game.interaction().get("action","")==command:
			app.goal_walk.clear()
			return true
		await wait_frames(1)
	check(false,"走到互动点 "+command)
	return false

func treasure() -> void:
	var progress := Journey.new()
	progress.hero_id=0
	progress.growth.seed_value=266
	progress.growth.lessons.assign(["move","market","run"])
	app.begin(progress)
	var game := app.game
	var f := game.fight
	# 独立的探索练习，只清掉路上的追兵。走路、进门、物资和宝箱均使用正式流程。
	f.enemies.clear()
	game.ambush_delay=55
	f.hero.hp-=65
	await wait_frames(70)
	if not await approach(C.door(0),"enter"):
		return
	check(await wait_for("house",105),"进屋提示")
	await wait_frames(94)
	tap(KEY_E)
	if game.room_id!=0:
		check(false,"进入果农小屋")
		return
	check(await wait_for("chest",180),"提示未开宝箱")
	await wait_frames(95)
	if not await approach(f.map.chest,"chest"):
		return
	await wait_frames(29)
	tap(KEY_E)
	check(app.hud.mode=="play" and game.run.growth.pending.is_empty(),"宝箱只发物资")
	await wait_frames(45)
	check(not game.has_chest() and 0 in game.run.growth.opened and 0 not in game.run.supplies,"红箱已开，竹箱未领")
	if not await approach(f.map.loot,"loot"):
		return
	await wait_frames(45)
	tap(KEY_E)
	await wait_frames(128)
	check(0 in game.run.supplies,"领过绷带")
	if not await approach(f.map.front,"front"):
		return
	await wait_frames(41)
	tap(KEY_E)
	await wait_frames(55)
	check(game.room_id==-1,"走出小屋")
	tap(KEY_E)
	await wait_frames(106)
	check(game.room_id==0 and not game.has_chest() and 0 in game.run.supplies and game.run.growth.pending.is_empty(),"重新进屋两个箱子保持开盖")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or args[0] not in ["intro","combat","treasure","pilot"]:
		quit(1)
		return
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_movie")
	var base := temp.get_path_absolute()
	app=RecordingGame.new()
	app.save_path=base+".json"
	app.best_path=base+".best"
	app.options_path=base+".options"
	root.add_child(app)
	app.is_testing=true
	print("record ",root.size," ",OS.get_cmdline_user_args())
	if args[0]=="combat":
		for id in [1,2,0,3]:
			await combat(id)
	elif args[0]=="intro":
		await intro()
	elif args[0]=="treasure":
		await treasure()
	else:
		app.begin(Journey.new())
		await wait_frames(96)
	for path in [app.save_path,app.best_path,app.options_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	app.queue_free()
	await process_frame
	print(frame," movie frames, ",errors," errors")
	quit(1 if errors else 0)

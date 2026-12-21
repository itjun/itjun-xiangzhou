extends SceneTree

# 按指定分辨率从实际 Godot 视口取图。只在测试专用临时目录中写进度。
const Main := preload("res://game/main.gd")
const Journey := preload("res://game/journey.gd")
const C := preload("res://game/catalog.gd")
const DT := 1.0/60
var app: Main
var dest: String
var errors := 0

func _initialize() -> void:
	call_deferred("run")

# 大片全白表示提交绘制时丢失了贴图。门牌、对白和高光不应占据这样大的纯白区域。
func has_blank_patch(frame: Image) -> bool:
	var stride := maxi(4,frame.get_width()/144)
	for y in range(0,frame.get_height()-stride*2,stride):
		var count := 0
		for x in range(0,frame.get_width(),stride):
			if frame.get_pixel(x,y)==Color.WHITE and frame.get_pixel(x,y+stride)==Color.WHITE and frame.get_pixel(x,y+stride*2)==Color.WHITE:
				count+=1
				if count>=4:
					return true
			else:
				count=0
	return false

func shot(id: String) -> void:
	app.hud.queue_redraw()
	app.world.queue_redraw()
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	if has_blank_patch(image):
		printerr("空白贴图 ",id)
		errors+=1
	var is_lossless := id in ["orchard","market","mill","door","inside","cards","bridge","sealed","opened"] and "quick" not in OS.get_cmdline_user_args()
	var result := image.save_png(dest.path_join(id+".png")) if is_lossless else image.save_jpg(dest.path_join(id+".jpg"),0.97)
	if result!=OK:
		errors+=1
	print(id,"  ",image.get_size())

func start(who := 1) -> void:
	var j := Journey.new()
	j.hero_id=who
	j.growth.seed_value=266
	app.begin(j)
	app.hud.fade=0
	app.game.random.seed=282
	app.game.fight.rng.seed=515
	app.game.transition=0
	app.hud.since=1

func locate(point: Vector2) -> void:
	var game := app.game
	game.fight.hero.pos=point
	game.zone=C.nearest_zone(point)
	game.guide_timer=0
	game._awake()
	game._refresh_route(0)
	app.world.follow(0,true)
	app.hud.fade=0
	game.transition=0
	game.toast_time=0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<3 or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]):
		quit(1)
		return
	dest=args[0]
	await create_timer(1.0).timeout
	root.mode=Window.MODE_WINDOWED
	await create_timer(1.2).timeout
	var size := Vector2i(int(args[1]),int(args[2]))
	root.size=size
	await create_timer(0.4).timeout
	if root.size!=size:
		printerr("窗口尺寸与验收目标不符 ",root.size," vs ",size)
		quit(1)
		return
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_gallery")
	var prefix := temp.get_path_absolute()
	app=Main.new()
	app.is_testing=true
	app.save_path=prefix+".json"
	app.options_path=prefix+".options"
	app.best_path=prefix+".best"
	root.add_child(app)
	app.set_physics_process(false)
	await process_frame
	await process_frame
	print("screen ",DisplayServer.screen_get_size()," GPU ",RenderingServer.get_video_adapter_name()," render ",root.size," root ",root.get_visible_rect())
	await shot("title")
	app._activate("new")
	await shot("choose")
	app._activate("start")
	await shot("stories")
	if "missions" in args:
		await missions()
		quit(1 if errors else 0)
		return
	start()
	for i in 3:
		var g := app.game
		var spot := g.plan.towers[i]
		locate(spot+Vector2(95,75))
		app.guide.menu("tower")
		await shot("box-%d"%i)
		g.fight.guard.begin(g,i)
		for k in 182:
			g.update(DT,Vector2.ZERO,true,false)
		app.guide.menu(["life","attack_tower","conquest"][g.fight.guard.kind])
		app.world.follow(0,true)
		await shot("tower-%d"%i)
		start()
	locate(C.world(646,596))
	app.guide.stop()
	await shot("roads")
	start()
	await shot("orchard")
	locate(C.door(0))
	app.guide.menu("house")
	await shot("door")
	app.game.interact()
	locate(app.game.fight.hero.pos)
	app.guide.menu("home0")
	await shot("inside")
	await chests()
	start()
	locate(C.zone(0))
	app.guide.stop()
	await shot("market")
	locate(C.zone(4))
	await shot("mill")
	app.game.run.is_key=true
	app.game.run.last=0
	locate(C.world(1067,521))
	app.game.set_goal(7)
	app.game._refresh_route(0)
	app.world.follow(0,true)
	app.guide.menu("bridge_right")
	await shot("bridge")
	app._activate("map")
	await shot("map")
	app._activate("play")
	app._activate("pause")
	await shot("pause")
	app._activate("options")
	await shot("volume")
	app._activate("close")
	app._activate("help")
	await shot("book")
	app._activate("close")
	app._activate("play")
	app.game.run.growth.award(0,app.game.run.hero_id)
	app.game._deal()
	app._cards()
	app.hud.since=1
	await shot("cards")
	app.card_delay=0
	app._take(0)
	app.game.fight.invulnerable=0
	app.game.fight.hurt(9999)
	app._sync()
	await shot("lost")
	if "all" in args:
		await tour()
	if "all" in args or "scenes" in args:
		await scenes()
	for path in [app.save_path,app.options_path,app.best_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	quit(1 if errors else 0)

func missions() -> void:
	for story in 4:
		var run := Journey.new()
		run.story=story
		run.hero_id=story
		run.growth.seed_value=317
		app.begin(run)
		var game := app.game
		locate(game.plan.points[0]+Vector2(128,32))
		await shot("mission-%d"%story)
		run.chapter=game.plan.points.size()-1
		game.select_goal()
		run.growth.ranks[run.hero().id+"_companion"]=1
		run.growth.ranks[run.hero().id+"_orbit"]=1
		locate(game.plan.points[-1])
		app._activate("interact")
		for n in 24:
			app._physics_process(DT)
		app.world.follow(0,true)
		await shot("leader-%d"%story)
		run.is_won=true
		game.is_dirty=true
		app._sync()
		await shot("film-%d"%story)
		app._activate("skip_film")
		await shot("ending-%d"%story)
	for file in [app.save_path,app.options_path,app.best_path]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)

func chests() -> void:
	var f := app.game.fight
	app.guide.stop()
	var at: Vector2=f.map.chest
	var here: Vector2=f.hero.pos
	locate(here)
	await shot("sealed")
	app._activate("map")
	app.hud.map_id=12
	await shot("map-sealed")
	app._activate("play")
	locate(at)
	app.game.interact()
	await shot("treasure")
	app.guide.stop()
	locate(here)
	if app.game.has_chest() or not 0 in app.game.run.growth.opened:
		errors+=1
	await shot("opened")
	app._activate("map")
	app.hud.map_id=12
	await shot("map-opened")
	app._activate("play")
	f.hero.hp-=20
	locate(f.map.loot)
	app.game.interact()
	locate(here)
	if not 0 in app.game.run.supplies:
		errors+=1
	await shot("collected")
	app.game.interact()
	locate(C.door(0))
	app.game.interact()
	locate(here)
	if app.game.has_chest() or app.game.room_id!=0:
		errors+=1
	await shot("return")

func tour() -> void:
	start()
	app.guide.stop()
	for id in C.ZONES.size():
		locate(C.zone(id))
		await shot("zone-%02d"%id)
	for id in C.HOUSES.size():
		locate(C.door(id))
		await shot("door-%02d"%id)
		app.game.interact()
		if app.game.room_id!=id:
			errors+=1
			continue
		locate(app.game.fight.hero.pos)
		await shot("room-%02d"%id)
		app.game.interact()
		if app.game.room_id!=-1:
			errors+=1
			start()
	for id in 4:
		var b: Array=C.BRIDGES[id]
		locate(C.world(b[0],b[1]))
		await shot("bridge-%02d"%id)
	for id in [4,5,7,9]:
		app.game.run.is_key=true
		if id==9:
			app.game.run.is_fair=true
		else:
			app.game.run.light(id)
			app.game._deal()
			app.game.choose(0)
		locate(C.zone(id))
		app.game.fight.time=2.7
		app.world.follow(0,true)
		await shot("after-%02d"%id)
	for i in 7:
		app.hud.chapter=i
		app.hud.screen("help")
		await shot("book-%02d"%i)

func scenes() -> void:
	for who in 4:
		start(who)
		app.guide.stop()
		locate(C.door(0))
		await shot("family-%02d"%who)
	var progress := Journey.new()
	progress.hero_id=1
	progress.is_key=true
	progress.last=0
	progress.growth.seed_value=153
	app.begin(progress)
	app.guide.stop()
	var game := app.game
	var f := game.fight
	f.enemies.clear()
	f.effects.clear()
	for id in [4,5,7,9]:
		locate(C.zone(id))
		game.stage=id
		game.wave=1
		game._finish_wave()
		if id!=9:
			game.run.growth.award([4,5,7].find(id),game.run.hero_id)
		game._deal()
		if id!=9:
			app._cards()
			app.hud.since=1
			if id==4:
				await shot("rare")
			app.card_delay=0
			app._take(0)
	app.guide.stop()
	app.hud.screen("bag")
	await shot("bag")
	app.hud.screen("play")
	locate(C.zone(11))
	game._boss()
	game.toast_time=0
	f.effects.clear()
	f.effect("flash",f.hero.pos,Color.WHITE,25,0.19)
	f.effects[-1].life=0.0000001
	for enemy in f.enemies:
		if enemy.kind=="boss":
			f._telegraph(enemy,"rush",f.hero.pos-Vector2(235,-49),1.14)
			enemy.windup=0.57
	app.guide.follow(game,0)
	app.world.follow(0,true)
	await shot("boss")
	f.enemies.clear()
	game._finish_wave()
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("arrival="):
			continue
		var arrival := Journey.new()
		if not arrival.restore(Journey.read(arg.trim_prefix("arrival="))) or not arrival.is_boss:
			errors+=1
			printerr("站台验收进度读档失败")
			return
		app.begin(arrival)
		app.guide.stop()
		progress=arrival
		game=app.game
		f=game.fight
	locate(C.door(17))
	game.interact()
	locate(f.hero.pos)
	app.guide.menu("train")
	await shot("platform")
	locate(f.map.side)
	game.interact()
	if not progress.is_won:
		printerr("上车未成功")
		errors+=1
	app._sync()
	await shot("film-train")
	app._activate("skip_film")
	await shot("win")

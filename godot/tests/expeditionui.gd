extends SceneTree

# 只向本测试窗口发输入，全程使用临时进度。
const Main := preload("res://game/main.gd")
const Run := Main.Expedition.Run
const Session := Main.Expedition
const Journey := Main.Journey
var app: Main
var trip: Session
var checks := 0
var failures := 0
var captures := ""
var prefix := ""

func _initialize() -> void:
	call_deferred("play")

func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label," ",app.hud.mode," / ",trip.screen()," ",trip.selected())
	return ok

func frames(count := 2) -> void:
	for tick in count:
		await process_frame

func key(code: int, pad := false) -> void:
	var event: InputEvent
	if pad:
		event=InputEventJoypadButton.new()
		event.button_index=code
	else:
		event=InputEventKey.new()
		event.keycode=code
	event.pressed=true
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)
	await frames()

func click(id: String) -> void:
	for slot in trip.slots:
		if slot.id==id:
			var e := InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.position=trip.to_global(slot.rect.get_center())
			e.pressed=true
			root.push_input(e,true)
			e.pressed=false
			root.push_input(e,true)
			await frames()
			return
	check(false,"找不到按钮 "+id)

func ready_page(mode: String, name := "") -> bool:
	for i in 70:
		if (app.hud.mode==mode or trip.screen()==mode and trip.since>0.24) and not (trip.visible and trip.slots.is_empty()):
			break
		await process_frame
	if not captures.is_empty():
		await frames(2)
	if not check(app.hud.mode==mode or trip.screen()==mode and trip.visible,"等候 "+mode):
		return false
	if not name.is_empty() and not captures.is_empty():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_jpg(captures.path_join(name+".jpg"),0.96)==OK,"截图 "+name)
	if trip.visible:
		for slot in trip.slots:
			var is_zone: bool=slot.id.begins_with("zone/")
			check((is_zone or trip.hit(slot.rect.get_center())==slot.id) and trip.SCREEN.encloses(slot.rect),"按钮可见 "+slot.id)
	return true

func start_app() -> void:
	app=load("res://main.tscn").instantiate()
	app.is_testing=true
	app.save_path=prefix+".json"
	app.best_path=prefix+".best"
	app.options_path=prefix+".options"
	root.add_child(app)
	trip=app.trip
	await frames(4)

func tick(count: int, axis := Vector2.ZERO, until := "") -> void:
	for i in count:
		trip.advance(1.0/60.0,axis,false,false)
		if until!="" and trip.screen()==until:
			break

func flow() -> void:
	if not await ready_page("title","town"):
		return
	check(app.hud.selected()=="venture" and not trip.is_stored,"默认进入全镇冒险")
	await key(KEY_ENTER)
	await key(JOY_BUTTON_A,true)
	check(app.hud.selected()=="campaign","选好家人后默认从果园一路玩到末班车")
	await key(KEY_ENTER)
	if not await ready_page("setup","gear"):
		return
	await key(KEY_TAB)
	await key(KEY_1)
	await key(KEY_0)
	await key(KEY_KP_2)
	await key(KEY_2)
	check(trip.seed_text.is_empty() and trip.is_family,"数字键不影响出发设置")
	for file in ["expedition/panels","expedition/session","handbook"]:
		var source := FileAccess.get_file_as_string("res://ui/"+file+".gd")
		for word in ["种子","随机",'"seed"','"shuffle"','"copy"',"clipboard_"]:
			check(not source.is_empty() and not source.contains(word),file+word)
	trip.seed_text="1022"
	check(trip.slots.all(func(s):return not s.id.begins_with("weapon")),"每人一把默认武器")
	await click("mode")
	check(not trip.is_family,"标准模式可选")
	await click("mode")
	await key(KEY_ENTER)
	if not await ready_page("walk","opening"):
		return
	check(trip.run.seed_value==1022 and trip.run.kit.weapon==0,"选姐姐直接在果园外落地")
	await key(KEY_M)
	if not await ready_page("map","valley"):
		return
	check(trip.slots.filter(func(s):return s.id.begins_with("visit/")).size()==18,"地图上可选十八扇门")
	check(trip.slots.filter(func(s):return s.id.begins_with("zone/")).size()==12,"地图保留十二个地区")
	await click("target/0")
	tick(1,Vector2.LEFT)
	check(trip.walk_action=="" and not trip.run.is_following,"手动走路能随时接管")
	await key(KEY_ENTER)
	tick(300,Vector2.ZERO,"fight")
	if not await ready_page("fight","orchard"):
		return
	var b := trip.run.battle
	check(trip.task_guide.label.is_empty(),"在果园战斗时收起赶路的指针")
	check(trip.run.focus().distance_to(trip.run.outside)<2,"战斗沿用进入时的街道坐标")
	await key(KEY_K)
	check(b.cooldown==0,"没有目标时不消耗大招")
	for i in 420:
		tick(1)
		if b.total_damage>0 and Run.Battle.Weapons.can_cast(b):
			break
	check(b.total_damage>0 and b.cooldown==0,"不按 J 也会攻击，大招留给玩家")
	await key(JOY_BUTTON_Y,true)
	check(not b.is_aiming and b.cooldown>0,"Y 一次直接释放")
	await key(KEY_SPACE)
	check(b.dodge_cd>0,"闪避")
	await key(KEY_M)
	await ready_page("map","route")
	var elapsed := trip.run.elapsed
	tick(100)
	check(trip.run.elapsed==elapsed and b.wave==1,"看地图暂停战斗")
	await click("journal")
	await ready_page("journal","journal")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	await key(KEY_H)
	await ready_page("manual","manual")
	await key(KEY_H)
	await key(KEY_ESCAPE)
	await ready_page("pause","pause")
	var saved := trip.run.snapshot()
	await click("home")
	await ready_page("title","carry")
	check(app.hud.selected()=="carry" and not Journey.exists(app.save_path),"首页只有合并后的继续冒险")
	check(Run.Progress.unpack(Journey.read(trip.save_path))==saved,"完整战斗落盘")
	app.queue_free()
	await frames()
	await start_app()
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	await ready_page("setup")
	await key(KEY_ENTER)
	await ready_page("confirm")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(app.hud.mode=="stories" and Run.Progress.unpack(Journey.read(trip.save_path))==saved,"取消换篇不会污染进度")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	await key(KEY_ENTER)
	if not await ready_page("fight"):
		return
	b=trip.run.battle
	check(b.combo==saved.battle.combo and trip.run.seed_value==1022 and b.cooldown>0,"冷启动保留武器和冷却")
	trip.focus_lost()
	check(trip.screen()=="pause","切到别的窗口自动暂停")
	await key(KEY_ESCAPE)
	tick(32)
	b.hero.pos=b.field.chest
	await key(KEY_E)
	check(b.is_box_open and trip.screen()=="fight" and not b.supply.is_empty(),"打开木箱直接领取，不切画面")
	# 这里专测操作状态，完整的战斗和走位由 valley.gd 逐帧跑。
	for i in 400:
		for z in b.enemies:
			b.strike(z,100000)
		tick(1)
		if b.is_cleared:
			break
	await ready_page("fight","cleared")
	await key(KEY_ENTER)
	tick(420,Vector2.ZERO,"walk")
	if not await ready_page("walk"):
		return
	check(not trip.run.card_sets.is_empty() and trip.run.stage==2,"交货后仍在街上，三选一")
	check(trip.run.focus().distance_to(trip.run.point())>0,"没有传送到下一处")
	tick(55)
	await ready_page("walk","cards")
	await key(KEY_Q)
	check(trip.run.kit.is_rerolled,"换一批")
	tick(18)
	await key(KEY_2)
	check(trip.run.kit.mastery==1 and trip.run.card_sets.is_empty() and trip.run.sites.size()==1 and not trip.run.camps.is_empty(),"主线与街边遭遇独立")
	# 构造一只漏开的苹果箱，带着已有物品从另一条街按地图折返。
	var cache: Dictionary=trip.run.caches[0]
	cache.open=false
	cache.key="苹果"
	trip.run.kit.pocket="糯米饭"
	trip.run.outside=Run.C.door(1)
	await key(KEY_M)
	await ready_page("map","unopened")
	await click("cache/0")
	for i in 60*25:
		tick(1)
		if cache.open:
			break
	check(cache.open and trip.screen()=="walk" and trip.run.stage==2 and trip.run.kit.pocket=="糯米饭","地图可直接找回漏开的苹果箱，沿途不触发其他战斗")
	await key(KEY_M)
	await ready_page("map")
	check(trip.slots.all(func(s):return not s.id.begins_with("cache/")),"已领取的箱子不再带路")
	await key(KEY_ESCAPE)
	trip.run.outside=trip.run.camps[0].at+Vector2(108,0)
	await key(KEY_E)
	check(trip.run.plan.is_tower,"直接敲钟守塔")
	tick(2)
	if not await ready_page("fight","tower"):
		return
	b=trip.run.battle
	check(b.field.in_ring(b.hero.pos) and trip.task_guide.label.is_empty(),"敲钟后原地守护")
	var start: Vector2=trip.run.checkpoint.entry
	b.hurt(1000,Vector2.ZERO)
	tick(1)
	if not await ready_page("lost","lost"):
		return
	check(not Run.Progress.unpack(Journey.read(trip.save_path)).is_empty(),"亲子模式保留重试点")
	await key(KEY_ENTER)
	check(trip.screen()=="fight" and trip.run.retries==1 and trip.run.battle.hero.pos==start and trip.run.kit.hp==trip.run.kit.maximum(),"满血从进入路口的位置重来")
	b=trip.run.battle
	await key(KEY_ENTER)
	tick(99)
	await frames()
	check(b.field.in_ring(b.hero.pos) and b.hero.pos.distance_to(b.field.post)>95,"按回车去守塔时不会站进塔身")
	if await ready_page("fight","guard"):
		check(trip.slots.all(func(slot):return slot.id!="follow"),"进圈后不再提示去守塔")
		check(trip.task_guide.label.is_empty(),"进圈后收起罗盘")

func directions() -> void:
	var road := Run.new(2,0,true,852,trip.run.town)
	trip.story=road.story
	trip.run=road
	road.choose(0)
	trip._switch("")
	var guide := trip.task_guide
	var start := road.outside
	for i in 8:
		road.outside=road.point()-Vector2.from_angle(i*PI/4)*1800
		guide.update(road)
		check(guide.sector==i and guide.arrival.is_empty(),"从不同方位找仓库 "+str(i))
	road.outside=start
	tick(45)
	await frames()
	check(guide.label=="木料仓库" and guide.BEARINGS[guide.sector]=="东北","开场白时也能看到仓库的方位")
	tick(166,Vector2.LEFT)
	tick(175,Vector2.UP)
	await frames()
	if not await ready_page("walk","compass"):
		return
	check(guide.BEARINGS[guide.sector]=="东南" and guide.DIRECTIONS[guide.sector]=="右下方","走到西北路口，仓库在右下方")
	check(not trip.SCREEN.has_point(trip.street.position+guide.target*trip.street.scale),"仓库在屏幕外")
	await click("beacon")
	check(road.is_walking_to_site and trip.walk_target==road.point(),"点屏幕边上的小旗去仓库")
	tick(600,Vector2.ZERO,"inside")
	if not await ready_page("inside","directions_indoors"):
		return
	check(guide.target==road.room.loot and guide.label=="修桥木板","进屋改指木板")
	await click("beacon")
	tick(360,Vector2.ZERO,"house")
	if not await ready_page("house"):
		return
	await key(KEY_1)
	tick(27,Vector2.UP)
	await frames()
	check(guide.target==road.room.front and guide.label=="正门" and guide.BEARINGS[guide.sector]=="正南","取完木板指向出口")
	await click("compass")
	tick(360,Vector2.ZERO,"walk")
	tick(72) # 等奖励从画面下方完全升起再检查每个按钮的边界
	await frames()
	if not await ready_page("walk","directions_reward"):
		return
	check(not road.card_sets.is_empty() and guide.target==road.point(),"出门选本领时能看到下一个地点")
	await key(KEY_2)
	await key(KEY_TAB)
	check(road.plan.is_tower and guide.target==road.point() and guide.label==road.active_site().name,"换目的地立刻更新指针和旗子")

func play() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		captures=args[0]
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_trip","tmp")
	prefix=temp.get_path_absolute()
	await start_app()
	await flow()
	if failures==0:
		await directions()
	if failures==0:
		await tour()
	app.queue_free()
	await frames()
	for suffix in [".json",".options",".best",".json.trip",".best.trip.standard",".best.trip.family"]:
		if FileAccess.file_exists(prefix+suffix):
			DirAccess.remove_absolute(prefix+suffix)
	print("Expeditionui: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func tour() -> void:
	app.guide.stop()
	var town := trip.run.town
	trip.run=Run.new(0,0,true,314,town)
	trip.run.stage=3
	trip.run.outside=Run.C.door(1)+Vector2(60,15)
	trip.run.choose(0)
	trip._switch("")
	tick(40)
	await key(KEY_ENTER)
	tick(420,Vector2.ZERO,"inside")
	if not await ready_page("inside","cellar"):
		return
	await key(KEY_ENTER)
	tick(360,Vector2.ZERO,"house")
	if not await ready_page("house","wagon"):
		return
	await key(KEY_2)
	check(trip.run.phase=="inside" and trip.run.flags.get("lane")==1,"选下巷后能继续在酿果坊走动")
	await key(KEY_ENTER)
	tick(360,Vector2.ZERO,"walk")
	check(trip.run.stage==4 and trip.run.is_escorting() and trip.run.companion!=Vector2.ZERO,"出门有果车相随")
	tick(80)
	var foot := (trip.run.outside-trip.world.camera)*trip.world.scale
	check(foot.y<465 and trip.run.card_sets[0].size()==3,"第三段奖励给果车和人物留出位置")
	# 把测试人物放到各篇终点，检查短片、保存和结算的衔接。
	for id in 5:
		trip.story=id
		trip.run=Run.new(id,id%4,true,1022,town)
		var road := trip.run
		road.stage=Run.Plan.LENGTH[id]
		road.choose(0)
		road.outside=road.point()
		road._begin_fight(0)
		trip._switch("")
		tick(152)
		check(road.battle.enemies.size()>0 and road.battle.enemies[0].maximum==Run.Plan.FAMILY_HP[id],"各篇亲子首领血量 "+str(id))
		await ready_page("fight","boss"+str(id))
		for z in road.battle.enemies:
			road.battle.strike(z,100000)
		tick(1)
		check(road.phase=="arrival","原地告别 "+str(id))
		tick(139,Vector2.ZERO,"won")
		if not await ready_page("film"):
			return
		check(app.film.story==id,"播放本篇结局")
		for frame in 45:
			if app.hud.since>=0.4:
				break
			await physics_frame
		await key(KEY_SPACE)
		if not await ready_page("won"):
			return
		check(not Journey.read(trip.save_path).has("state"),"通关后不再续战")
		await click("ledger")
		await ready_page("ledger")
		await click("back")
		await key(KEY_R)
		check(app.hud.mode=="film","重看结局")
		await key(KEY_ESCAPE)
		await ready_page("won")
	await click("home")
	check(app.hud.completed==[0,1,2,3,4],"五个结局在首页可回看")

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
	check(app.hud.selected()=="venture" and app.hud.slots.all(func(s):return s.id not in ["new","continue"]),"全镇只有一个冒险入口")
	await press(KEY_ENTER)
	check(app.hud.mode=="choose","键盘进入选人")
	await press(JOY_BUTTON_DPAD_DOWN,true)
	check(app.hud.selection==2 and app.hud.is_pad,"手柄选人")
	await press(JOY_BUTTON_DPAD_UP,true)
	await photo("choose")
	await press(JOY_BUTTON_A,true)
	check(app.hud.mode=="stories" and app.guide.current=="keeper" and not Journey.exists(app.save_path),"守望爷爷介绍故事，选择前不改存档")
	await photo("stories")
	check(app.hud.selected()=="campaign","故事页先选中五章主线")
	await press(JOY_BUTTON_DPAD_DOWN,true)
	check(app.hud.selected()=="story0","进入单章重玩的苹果篇")
	await press(JOY_BUTTON_DPAD_DOWN,true)
	check(app.guide.current=="story1","爷爷介绍钟楼")
	await press(JOY_BUTTON_A,true)
	check(app.hud.mode=="expedition" and app.trip.screen()=="setup" and app.trip.story==1,"手柄选钟楼后只有种子与难度")
	# 继续覆盖旧探索存档的控制和结局回放，旧槽不再通过首页进入。
	app._home()
	var legacy := Journey.new()
	legacy.story=1
	app.begin(legacy)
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
	var towers := {}
	for slot in app.hud.slots:
		if slot.id.begins_with("tower"):
			check(app.hud.at(slot.rect.get_center())==slot.id and app.hud.TOWN_RECT.encloses(slot.rect),"塔标完整可点 "+slot.id)
			towers[slot.id]=slot.rect.get_center()
	check(towers.size()==18,"地图显示全镇十八座塔")
	await photo("map")
	await click(towers["tower12"])
	check(app.hud.mode=="play" and app.game.tower_goal==12 and app.game.target()==app.game.plan.towers[12],"鼠标选塔后精灵带路")
	await press(KEY_M)
	check(app.hud.selected()=="tower12","打开地图时定位已标记的塔")
	await press(JOY_BUTTON_DPAD_RIGHT,true)
	check(app.hud.selected()=="tower13","手柄切换塔标")
	await press(JOY_BUTTON_A,true)
	check(app.hud.mode=="play" and app.game.tower_goal==13,"手柄选塔")
	await press(KEY_M)
	await press(KEY_J)
	check(app.game.tower_goal==-1 and not app.game.is_marked,"地图一键回主线")
	await press(KEY_M)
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
	check(app.hud.mode=="title" and Journey.exists(app.save_path) and not app.hud.has_trip,"旧档仍在原位置，不占冒险槽")
	await photo("continue")
	var snapshot := Journey.new()
	check(snapshot.restore(Journey.read(app.save_path)),"可恢复旧探索数据")
	app.begin(snapshot)
	check(app.hud.mode=="play" and app.game.run.elapsed>0 and app.game.fight.hero.pos==C.orchard_start(),"旧档能恢复到原检查点")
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
	check(app.hud.mode=="film" and not FileAccess.file_exists(app.save_path),"登车先存成绩，再播放短片")
	check(Journey.read(app.best_path).has("seconds"),"保存成绩")
	await press(KEY_ESCAPE)
	check(app.hud.mode=="win" and not app.film.visible,"上车结算并清除本次进度")
	await photo("win")
	for i in 5:
		var j := Journey.new()
		j.story=i
		j.hero_id=i%4
		j.elapsed=123
		j.kills=44
		app.begin(j)
		j.is_won=true
		if i==0:
			var actual := app.best_path
			app.best_path=prefix+"/missing/best.json"
			app._sync()
			check(app.hud.mode=="save_error" and not app.film.is_playing(),"写入失败时先等保存成功")
			app.best_path=actual
			app._activate("save_again")
		else:
			app._sync()
		var before := j.snapshot()
		var record := FileAccess.get_file_as_bytes(app.best_path)
		await press(JOY_BUTTON_A,true)
		check(app.hud.mode=="film" and app.film.story==i and not app.world.visible,"连按登车不会跳过短片 "+str(i))
		check(app.film.is_playing() and app.film.stream.resource_path==app.film.path_for(i),"对应的过场视频已启动 "+str(i))
		check(app.hud.slots.size()==1 and app.hud.selected()=="skip_film","播放时隐藏统计和战斗 "+str(i))
		await wait_ticks(18)
		var first: Array=app.film.CLIPS[i].lines[0]
		for n in 216:
			if app.guide.current==first[1] or app.hud.mode!="film":
				break
			await physics_frame
		var ending := "win" if i==4 else "ending"+str(i)
		check(app.guide.current==ending and app.film.stream_position>=first[0],"按影片时间启动结局台词 "+str(i))
		check(j.snapshot()==before,"看过场期间战斗和计时冻结 "+str(i))
		await photo("film"+str(i))
		await press(KEY_SPACE)
		check(app.hud.mode=="win" and app.guide.current=="" and app.film.stream==null,"空格跳过并停止解码与人声")
		check(app.hud.selected()=="new" and app.hud.at(Vector2(250,588))=="home","成绩页可以再玩或返回")
		await photo("finale"+str(i))
		await press(KEY_R)
		check(app.hud.mode=="film" and app.film.story==i and app.film.stream_position<0.45,"从头重看结局 "+str(i))
		if i%2==0:
			await click(Vector2(1150,44))
		else:
			await press(JOY_BUTTON_B,true)
		check(app.hud.mode=="win" and j.snapshot()==before and FileAccess.get_file_as_bytes(app.best_path)==record,"重播、跳过不改变成绩 "+str(i))
	await click(Vector2(251,588))
	check(app.hud.mode=="title" and not Journey.exists(app.save_path),"返回首页不复活通关存档")
	check(app.hud.completed==[0,1,2,3,4] and Journey.completed({"seconds":35})==[4],"旧成绩默认只解锁电车，新成绩分开解锁")
	check(Journey.completed({"stories":{"3":{"seconds":69},"1":false,"4":{"seconds":-2}}})==[3],"忽略损坏的故事成绩")
	var saved := Journey.new()
	saved.story=1
	saved.elapsed=81
	saved.save(app.save_path)
	var saved_bytes := FileAccess.get_file_as_bytes(app.save_path)
	app._home()
	await process_frame
	await process_frame
	await click(Vector2(161,562))
	check(app.hud.mode=="archive","首页进入已完成的结局")
	await click(Vector2(257,452))
	check(app.hud.mode=="film" and app.film.story==3 and app.game==null,"不重新闯关直接回看乐园")
	await press(KEY_ESCAPE)
	check(app.hud.mode=="archive" and app.hud.cursor==3,"从首页重播后仍选中原来的故事")
	await press(KEY_ESCAPE)
	check(app.hud.mode=="title" and not app.hud.has_trip and FileAccess.get_file_as_bytes(app.save_path)==saved_bytes,"回看结局不影响另一局进度")
	for path in [app.best_path,app.options_path,app.save_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("Controls: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

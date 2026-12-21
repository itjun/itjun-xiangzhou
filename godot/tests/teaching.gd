extends SceneTree
# 由入口节点接收真实输入事件。所有读写都隔离到本轮临时目录。
const Main := preload("res://game/main.gd")
const Journey := preload("res://game/journey.gd")
const C := preload("res://game/catalog.gd")
const DT := 1.0/60
var checks := 0
var failures := 0
var app: Main
var prefix: String

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr(label," screen=",app.hud.mode," voice=",app.guide.current)

func tick(frames: int) -> void:
	for i in frames:
		app._physics_process(DT)

func key(code: int, is_down := true, is_pad := false) -> void:
	var ev: InputEvent
	if is_pad:
		ev=InputEventJoypadButton.new()
		ev.button_index=code
	else:
		ev=InputEventKey.new()
		ev.keycode=code
	ev.pressed=is_down
	root.push_input(ev,true)

func tap(code: int,is_pad := false) -> void:
	key(code,true,is_pad)
	key(code,false,is_pad)
	await process_frame
	await process_frame

func click(id: String) -> void:
	for slot in app.hud.slots:
		if slot.id!=id:
			continue
		var ev := InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.position=app.hud.to_global(slot.rect.get_center())
		ev.pressed=true
		root.push_input(ev,true)
		ev.pressed=false
		root.push_input(ev,true)
		await process_frame
		await process_frame
		return
	check(false,"没有找到控件 "+id)

func mount() -> void:
	app=Main.new()
	app.is_testing=true
	app.save_path=prefix+".json"
	app.best_path=prefix+".best"
	app.options_path=prefix+".options"
	root.add_child(app)
	app.set_physics_process(false)
	await process_frame
	await process_frame

# 旧探索的教学、旧牌组和存档仍做独立回归，不能把旧入口放回标题页。
func resume_exploration() -> void:
	app.hud.saved=Journey.read(app.save_path)
	app._activate("continue")
	await process_frame
	await process_frame

func pages() -> void:
	await click("guidebook")
	check(app.trip.screen()=="manual","首页展示合并后的冒险手册")
	await tap(KEY_ESCAPE)
	check(app.hud.mode=="title","关闭手册回首页")
	app._activate("help")
	await process_frame
	await process_frame
	for i in 7:
		await click("chapter"+str(i))
		check(app.hud.chapter==i,"手册目录 "+str(i))
	await tap(KEY_ESCAPE)
	check(app.hud.mode=="title","首页手册原路返回")
	await click("options")
	await click("vol_voice_-")
	await click("vol_music_-")
	await click("vol_fx_+")
	check(app.hud.volumes=={"voice":85,"music":65,"fx":85},"三个音量分别调节")
	await click("mute")
	app.free()
	await mount()
	check(app.hud.volumes=={"voice":85,"music":65,"fx":85} and app.hud.is_muted,"重启保留音量和静音")
	await click("venture")
	await tap(KEY_RIGHT)
	check(app.guide.current=="choose1","选人介绍")
	await tap(KEY_ENTER)
	check(app.hud.mode=="stories" and app.guide.current=="keeper","听爷爷介绍故事")
	tick(400)
	check(app.guide.current=="story0","介绍完后朗读默认选中的苹果故事")
	var mouse := InputEventMouseMotion.new()
	for name in ["story1","story2","story3"]:
		var slot := app.hud.slots.filter(func(s):return s.id==name)
		mouse.position=app.hud.to_global(slot[0].rect.get_center())
		root.push_input(mouse,true)
		tick(5)
	check(app.guide.current=="story0","鼠标滑过时不打断介绍")
	tick(20)
	check(app.guide.current=="story3","停在乐园后再介绍乐园")
	await click("story4")
	check(app.trip.screen()=="setup" and app.trip.story==4,"电车故事进入统一冒险")
	app._home()
	var progress := Journey.new()
	progress.hero_id=1
	progress.story=4
	app.begin(progress)
	tick(25)
	check(app.hud.mode=="play" and app.guide.current=="welcome" and not app.guide.player.playing,"静音仍有文字")
	await tap(KEY_H)
	check(app.hud.mode=="help","游戏内快捷键")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await click("help")
	await tap(JOY_BUTTON_B,true)
	check(app.hud.mode=="pause","暂停菜单手册原路返回")
	await click("options")
	await click("mute")
	await click("close")
	await click("play")

func movement() -> void:
	var f := app.game.fight
	var g := app.guide
	f.enemies.clear()
	var z := f.spawn("walker",f.hero.pos+Vector2(42,0))
	z.delay=0
	f.invulnerable=0
	g.say("turn")
	tick(1)
	check(g.current=="roll" and g.practice>2.9 and "roll" in app.game.run.growth.lessons,"第一次闪避安全练习，危险打断指路")
	var before := f.time
	tick(60)
	check(f.time-before<0.3 and z.windup>0 and f.hero.hp==f.hero.maximum,"首次教学放慢时间")
	await tap(KEY_K)
	key(KEY_SPACE)
	tick(1)
	check(f.dodge_left>0 and not f.is_aiming and g.practice==0 and g.current=="nice_roll","空格闪避结束教学")
	tick(83)
	key(KEY_SPACE)
	check(f.dodge_count==1,"一直按着不能连闪")
	key(KEY_SPACE,false)
	await tap(JOY_BUTTON_LEFT_SHOULDER,true)
	check(f.dodge_count==2 and app.hud.is_pad,"手柄左肩")
	await tap(KEY_ESCAPE)
	var left := f.dodge_left
	tick(100)
	check(f.dodge_left==left and app.hud.mode=="pause","动作中暂停保留准确时间")
	await tap(KEY_ESCAPE)
	tick(29)
	check(f.dodge_left==0 and f.dodge_count==2,"继续后不多闪一次")
	await tap(KEY_M)
	await tap(KEY_SPACE)
	check(f.dodge_count==2,"地图中空格不会闪避")
	if app.hud.mode=="map":
		await tap(KEY_ESCAPE)
	f.enemies.clear()
	g.menu("move")
	await tap(KEY_T)
	check(g.current=="" and app.game.run.growth.is_skipped,"可跳过教学")
	await tap(KEY_ESCAPE)
	await click("teach")
	check(not app.game.run.growth.is_skipped and app.game.run.growth.lessons.is_empty(),"可重看教学")
	g.stop()
	f.hero.pos=C.door(0)
	tick(1)
	check(g.current=="house" and g.key(false)=="E" and g.key(true)=="A","到门口切换两种按键提示")
	await tap(KEY_E)
	tick(30)
	check(app.game.room_id==0 and g.current=="home0" and g.practice==0,"首次进入房间不再提示旧操作")
	g.stop()
	await tap(KEY_R)
	check(g.current=="home0","重听最近一句")
	f.hero.pos=f.map.chest
	await tap(KEY_E)
	check(app.hud.mode=="play" and app.game.run.growth.opened==[0] and app.game.run.growth.pending.is_empty(),"开箱不弹卡")
	check(app.game.run.shields==1 and app.game.run.growth.ranks.is_empty(),"满血时只领一次护盾")
	tick(25)
	f.hero.pos=f.map.front
	await tap(KEY_E)
	check(app.game.room_id==-1,"回到室外")
	tick(25)

func rewards() -> void:
	var g := app.game.run.growth
	g.seed_value=384
	g.award(0,app.game.run.hero_id)
	app.game._deal()
	app._sync()
	await process_frame
	await process_frame
	var candidates := g.choices.duplicate()
	var first := g.pending.size()
	await tap(KEY_2)
	await tap(KEY_SPACE)
	check(g.pending.size()==first,"刚弹出时拦住误按")
	tick(30)
	await tap(KEY_SPACE)
	check(g.pending.size()==first,"空格不会确认卡片")
	await tap(KEY_ESCAPE)
	await click("home")
	check(app.hud.mode=="title","未选择先保存")
	await resume_exploration()
	g=app.game.run.growth
	check(app.hud.mode=="cards" and g.choices==candidates and g.pending.size()==1,"重启恢复同一批卡")
	tick(30)
	await tap(JOY_BUTTON_DPAD_RIGHT,true)
	await tap(JOY_BUTTON_A,true)
	await tap(JOY_BUTTON_A,true)
	check(g.pending.is_empty() and g.rank(candidates[1])==1,"手柄选择，连按不重复领取")
	g.award(1,app.game.run.hero_id)
	app.game._deal()
	app._sync()
	tick(28)
	await tap(KEY_3)
	check(app.hud.mode=="play" and g.pending.is_empty(),"数字键确认")
	var state := Journey.read(app.save_path)
	check(state.growth.pending.is_empty() and state.growth.ranks.size()>=2,"确认后立即写盘")
	tick(30)
	await tap(KEY_ESCAPE)
	await click("bag")
	check(app.hud.mode=="bag","随时查看已选卡")
	await tap(KEY_ESCAPE)
	await click("play")
	var real_path := app.save_path
	app.save_path=prefix+"/no-folder/save.json"
	g.award(2,app.game.run.hero_id)
	app.game._deal()
	app._sync()
	check(app.hud.mode=="save_error" and app.game.is_dirty and app.hud.error!="" and app.guide.current=="retry_save","写入失败提示并保留现场")
	var pending := g.choices.duplicate()
	app._activate("save_again")
	check(app.hud.mode=="save_error" and g.choices==pending,"保存反复失败不重抽")
	app.save_path=real_path
	app._activate("save_again")
	await process_frame
	await process_frame
	check(app.hud.mode=="cards" and Journey.read(real_path).growth.choices==pending and not app.game.is_dirty,"重试保存成功，原牌还在")
	tick(26)
	await tap(KEY_ENTER)
	tick(30)
	check(app.hud.mode=="play","回车确认")
	var hp := app.game.fight.hero.hp
	app.game.fight.invulnerable=0
	app.game.fight.hurt(9999)
	tick(2)
	check(app.hud.mode=="play" and app.game.fight.hero.hp==hp and app.game.run.shields==0,"泡泡盾挡住第一次致命伤害")
	check(app.guide.current=="shield","精灵提醒护盾已使用")
	tick(92)
	app.game.fight.hurt(9999)
	tick(2)
	check(app.hud.mode=="lost","护盾用掉并结束受击保护后倒下")
	await process_frame
	await process_frame
	var learned := g.ranks.duplicate()
	await tap(KEY_ENTER)
	check(app.game.run.growth.ranks==learned and app.game.run.retries==1 and app.guide.current=="back","重试保留本领与配音")
	check(app.game.run.shields==0 and app.game.run.growth.opened==[0],"重试保留开盖状态，护盾不补发")

func instant_hit() -> void:
	var progress := Journey.new()
	progress.hero_id=0
	app.begin(progress)
	app.game.transition=0
	var f := app.game.fight
	f.enemies.clear()
	var enemy := f.spawn("walker",f.hero.pos+Vector2(51,0))
	enemy.hp=1
	key(KEY_SPACE)
	key(KEY_SPACE,false)
	var saved := Journey.read(app.save_path)
	check(saved.kills==1 and saved.growth.choices.is_empty() and saved.growth.pending.is_empty(),"闪避触发最后一击，在下次物理帧前已写盘")
	check(f.fallen.is_empty() and app.hud.mode=="play","闪避击杀不弹卡")
	await process_frame
	tick(26)
	await tap(KEY_1)
	tick(1)
	check(progress.kills==1 and progress.growth.pending.is_empty(),"恢复冒险后不重复计入")
	progress=Journey.new()
	app.begin(progress)
	f=app.game.fight
	f.enemies.clear()
	enemy=f.spawn("walker",f.hero.pos+Vector2(74,0))
	app._activate("cast")
	app._activate("cast")
	saved=Journey.read(app.save_path)
	check(enemy.hp==0 and saved.growth.pending.is_empty() and saved.kills==1,"大招起手击杀立即结算")

func card_voice() -> void:
	var progress := Journey.new()
	app.begin(progress)
	var g := progress.growth
	g.award(0,progress.hero_id)
	app.game._deal()
	app.guide.menu("skill0")
	app._sync()
	tick(35)
	check(app.hud.mode=="cards" and app.guide.current=="skill0","守塔后先说完刚放的大招")
	tick(161)
	check(app.guide.current=="defended" and "defended" in Journey.read(app.save_path).growth.lessons,"第一次选卡提示接在技能之后，只播一次")
	tick(350)
	check(app.guide.current=="","没有重复读选卡提示")
	progress=Journey.new()
	app.begin(progress)
	progress.growth.award(0,progress.hero_id)
	app.game._deal()
	app.guide.menu("skill0")
	app._sync()
	tick(28)
	await tap(KEY_2)
	check(app.hud.mode=="play" and app.guide.current=="skill0","不必等语音结束才能选卡，也不打断新技能介绍")
	tick(295)
	check(app.guide.current!="defended","已经选完，不补播选卡提示")

func migration() -> void:
	var paths := OS.get_cmdline_user_args()
	if paths.is_empty():
		return
	# 可选的实档副本只读，用本轮新建的临时存档验证进度保留。
	var bytes := FileAccess.get_file_as_bytes(paths[0])
	var file := FileAccess.open(app.save_path,FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	app._home()
	await process_frame
	await process_frame
	await resume_exploration()
	check(app.hud.mode=="play" and app.game.run.growth.pending.is_empty(),"旧档不再发卡")
	check(FileAccess.get_file_as_bytes(app.save_path+".bak")==bytes,"用户副本逐字节匹配")
	check(app.hud.mode=="play" and app.game.run.hero_id==1 and app.game.run.lights==[5,7,4] and app.game.goal_id==9,"旧档回到风车田，前往乐园")
	await tap(KEY_ESCAPE)
	await click("home")
	await resume_exploration()
	check(app.hud.mode=="play" and app.game.run.growth.ranks.is_empty(),"再次进入不再补发")

func run() -> void:
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_walkup")
	prefix=temp.get_path_absolute()
	await mount()
	await pages()
	await movement()
	await rewards()
	await instant_hit()
	await card_voice()
	await migration()
	for path in [app.save_path,app.options_path,app.best_path,app.save_path+".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("Teaching: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

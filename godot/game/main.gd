extends Node2D

const Adventure := preload("res://game/adventure.gd")
const Town := preload("res://game/town.gd")
const Journey := preload("res://game/journey.gd")
const C := preload("res://game/catalog.gd")
const Art := preload("res://ui/art.gd")
const World := preload("res://ui/world.gd")
const Hud := preload("res://ui/hud.gd")
const Combat := preload("res://game/combat.gd")
const Guide := preload("res://game/guide.gd")
const Score := preload("res://game/score.gd")

var world := World.new()
var hud := Hud.new()
var game: Adventure
var town: Town
var audio := []
var clips := {}
var music := Score.new()
var guide := Guide.new()
var card_delay := 0.0
var is_card_prompt_due := false
var previous_menu := "title"
var failed_screen := ""
var retry_action := ""
var is_space_down := false
var is_shoulder_down := false
var is_focused := true
var options_path := "user://options.json"
var save_path := Journey.FILE
var best_path := Journey.BEST
var tapped := false
var is_mouse_fire := false
var is_button_fire := false
var is_transitioning := false
var stick_repeat := 0.0
var goal_walk := PackedVector2Array()
var last_switch := -1
var is_testing := false

func _ready() -> void:
	get_tree().auto_accept_quit=false
	var art := Art.new()
	world.art=art
	hud.art=art
	world.hide()
	add_child(world)
	add_child(hud)
	for j in range(10):
		var player := AudioStreamPlayer.new()
		player.volume_db=-12
		add_child(player)
		audio.append(player)
	guide.is_testing=is_testing
	hud.guide=guide
	add_child(guide.player)
	music.is_testing=is_testing
	add_child(music)
	var options := Journey.read(options_path)
	hud.is_muted=options.get("mute",false) is bool and options.get("mute",false)
	for id in hud.volumes:
		var level = options.get(id)
		if Journey._integer(level,100):
			hud.volumes[id]=int(level)
	_volume()
	_home()

func _exit_tree() -> void:
	guide.stop()
	guide.player.stream=null
	for player in audio:
		player.stop()
		player.stream=null

func _home() -> void:
	world.hide()
	world.game=null
	game=null
	hud.game=null
	hud.error=""
	guide.stop()
	music.encounter=0
	var old := Journey.read(save_path)
	hud.is_bad_save=Journey.exists(save_path) and not Journey.new().restore(old)
	hud.saved={} if hud.is_bad_save else old
	hud.best=Journey.read(best_path)
	if not Journey.valid_seconds(hud.best.get("seconds")):
		hud.best={}
	if hud.is_bad_save:
		hud.error="进度文件打不开。开始新冒险前会再次提醒你。"

	hud.screen("title")

func _save(action := "") -> bool:
	if not game:
		return true
	if game.run.is_won and not game.run.record(best_path):
		hud.error="通关成绩还没保存。请检查存储空间，再试一次。"
	elif not game.run.save(save_path):
		hud.error="进度还没保存。请检查存储空间，再试一次。"
	else:
		game.is_dirty=false
		hud.saved_hint=1.7
		hud.error=""
		return true
	if hud.mode!="save_error":
		failed_screen=hud.mode
		retry_action=action
		hud.screen("save_error")
	guide.menu("retry_save")
	return false

func _sync() -> void:
	if game.run.is_won:
		guide.menu("win")
		hud.screen("win")
	elif game.fight.hero.hp<=0:
		guide.menu("retry" if not game.run.lights.is_empty() else ("key_safe" if game.run.is_key else "lost"))
		hud.screen("lost")
		game.is_dirty=true
		_sound("life-lost")
	elif not game.run.growth.pending.is_empty():
		_cards()
	if game.is_dirty:
		_save()

func begin(progress: Journey) -> void:
	card_delay=0
	if not town:
		town=Town.new()
	game=Adventure.new(town,progress)
	hud.game=game
	world.game=game
	game._refresh_route(0)
	world.follow(0,true)
	world.show()
	hud.screen("play")
	goal_walk.clear()
	guide.reset(game)
	music.encounter=0
	hud.fade=0.22
	hud.saved_hint=0
	tapped=false
	is_mouse_fire=false
	_sync()

func _sound(key: String) -> void:
	if hud.is_muted or is_testing or not is_focused or hud.volumes.fx==0:
		return
	if not clips.has(key):
		clips[key]=load("res://sound/"+key+".wav")
	for player in audio:
		if not player.playing:
			player.volume_linear=0.26*float(hud.volumes.fx)/100*(0.54 if guide.player.playing else 1.0)
			player.stream=clips[key]
			player.play()
			return

func _volume() -> void:
	guide.player.volume_linear=0.0 if hud.is_muted else float(hud.volumes.voice)/100
	if hud.is_muted or hud.volumes.voice==0:
		guide.player.stop()
	for player in audio:
		if hud.is_muted or hud.volumes.fx==0:
			player.stop()
		else:
			player.volume_linear=0.26*float(hud.volumes.fx)/100

func _options() -> void:
	_volume()
	var opts: Dictionary = hud.volumes.duplicate()
	opts.mute=hud.is_muted
	hud.error="" if Journey.write(options_path,opts) else "声音设置还没存好，下次启动时要再调一次。"

func _cards() -> void:
	goal_walk.clear()
	tapped=false
	is_mouse_fire=false
	is_button_fire=false
	hud.screen("cards")
	card_delay=0.32
	is_card_prompt_due=guide.is_feedback()
	if not is_card_prompt_due:
		guide.stop()
		_card_prompt()
	_sound("tower-chime")

func _card_prompt() -> void:
	is_card_prompt_due=false
	var g := game.run.growth
	var id: String = {"level":"level","station":"rare","chest":"item"}[g.source()]
	if not g.is_skipped and id not in g.lessons:
		guide.menu(id)
		g.lessons.append(id)
		game.is_dirty=true

func _take(index: int) -> void:
	if hud.mode!="cards" or card_delay>0:
		return
	var card := game.choose(index)
	if card.is_empty():
		return
	card_delay=0.29
	is_card_prompt_due=false
	if game.run.growth.pending.is_empty():
		hud.screen("play")
		if guide.is_feedback():
			_sync()
			return
		if not guide.waiting.is_empty():
			guide.menu(guide.waiting.pop_front())
		elif not game.run.growth.is_skipped and guide.time>=guide.cooldowns.get("chosen",0.0):
			guide.menu("upgrade" if game.run.growth.rank(card)>1 else "chosen")
			guide.cooldowns.chosen=guide.time+25
		else:
			guide.stop()
	_sync()

func _resume() -> void:
	guide.stop()
	if game.run.growth.pending.is_empty():
		hud.screen("play")
	else:
		_cards()

func _dodge() -> void:
	if hud.mode!="play" or game.transition>0:
		return
	goal_walk.clear()
	if game.fight.dodge(_move(1.0/60,false,false)):
		guide.practice=0
		_finish_action()

func _finish_action() -> void:
	if not game.fight.fallen.is_empty():
		game.finish_action()
		guide.follow(game,0)
		_sync()
	_sounds()

func _sounds() -> void:
	for key in game.fight.sounds:
		_sound(key)
	game.fight.sounds.clear()

func _activate(command: String) -> void:
	if command=="" or is_transitioning:
		return
	is_transitioning=true
	var before := hud.mode
	_execute(command)
	is_transitioning=false
	if before!=hud.mode:
		is_mouse_fire=false
		is_button_fire=false
		tapped=false
		last_switch=Engine.get_process_frames()
		_sound("tower-chime" if command=="start" else "block")

func _execute(command: String) -> void:
	match command:
		"quit": _exit()
		"back": _home()
		"home":
			if _save("home"):
				_home()
				guide.say("saved")
		"save_again":
			if _save():
				var action := retry_action
				retry_action=""
				hud.screen(failed_screen)
				guide.stop()
				if action!="":
					_execute(action)
		"continue":
			var saved := Journey.new()
			if saved.restore(hud.saved):
				begin(saved)
				if hud.saved.version==1 and not game.is_dirty and hud.mode=="play":
					_save()
			else:
				hud.error="无法继续，上次进度读取失败"
		"help","options","bag":
			previous_menu=hud.mode
			hud.screen(command)
			guide.menu("book" if command=="help" else "")
		"close":
			hud.error=""
			guide.stop()
			hud.screen(previous_menu)
		"new","choose":
			hud.error=""
			if game and game.run.is_won:
				_home()
			hud.screen("choose")
			guide.menu("select")
		"go":
			if Journey.exists(save_path):
				hud.screen("replace")
				guide.menu("replace")
			else:
				_execute("start")
		"start":
			var fresh := Journey.new()
			fresh.hero_id=hud.selection
			if fresh.save(save_path):
				begin(fresh)
			else:
				hud.error="还不能保存进度，请检查磁盘空间"
				guide.menu("retry_save")
		"play": _resume()
		"retry":
			game.retry()
			hud.screen("play")
			world.follow(0,true)
			goal_walk.clear()
			guide.reset(game,true)
			_sync()
		"map","pause":
			if game:
				hud.screen(command)
				guide.stop()
				if command=="pause":
					guide.say("pause",1,30)
		"mute":
			hud.is_muted=not hud.is_muted
			_options()
		"repeat": guide.repeat()
		"skip":
			guide.skip(game)
			_save()
		"teach":
			game.run.growth.is_skipped=false
			game.run.growth.lessons.clear()
			guide.reset(game)
			if game.run.growth.pending.is_empty():
				hud.screen("play")
			else:
				_cards()
			game.is_dirty=true
			_save()
		"dodge": _dodge()
		"cast":
			if game and hud.mode=="play":
				game.fight.cast()
				_finish_action()
		"follow":
			game.select_goal()
			game._refresh_route(0)
			_resume()
		"interact": _interact()
		_:
			if command.begins_with("hero"):
				hud.selection=int(command.trim_prefix("hero"))
				hud.cursor=hud.selection
				guide.menu("choose"+str(hud.selection))
				_sound("block")
			elif command.begins_with("card"):
				_take(int(command.trim_prefix("card")))
			elif command.begins_with("chapter"):
				hud.cursor=int(command.trim_prefix("chapter"))
				hud.chapter=hud.cursor
			elif command.begins_with("vol_"):
				var volume_id := command.get_slice("_",1)
				var delta := 10 if command.ends_with("+") else -10
				hud.volumes[volume_id]=clampi(hud.volumes[volume_id]+delta,0,100)
				hud.is_muted=false
				_options()
				if volume_id=="voice" and not guide.player.playing:
					guide.menu("welcome")
				elif volume_id=="fx":
					_sound("flower")
			elif command.begins_with("mark"):
				var index := int(command.trim_prefix("mark"))
				game.set_goal(index-12 if index>=12 else index,index>=12,true)
				game._refresh_route(0)
				game.message("已标记 "+game.target_name() if game.room_id<0 else "出门后跟着精灵走")
				_resume()

func _exit() -> void:
	if _save("quit"):
		get_tree().quit()

func _notification(what: int) -> void:
	if not is_node_ready() or is_testing:
		return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		_exit()
	if what==NOTIFICATION_APPLICATION_FOCUS_IN:
		is_focused=true
		guide.is_focused=true
		music.is_focused=true
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		is_focused=false
		guide.is_focused=false
		music.is_focused=false
		is_mouse_fire=false
		is_button_fire=false
		is_space_down=false
		is_shoulder_down=false
		tapped=false
		guide.stop()
		for player in audio:
			player.stop()
		if hud.mode=="play":
			hud.screen("pause")
			_save()

func _cancel() -> void:
	match hud.mode:
		"play":
			if game.fight.is_aiming:
				game.fight.cancel()
				guide.stop()
			else:
				_activate("pause")
		"cards": _activate("pause")
		"map","pause": _activate("play")
		"choose": _activate("back")
		"help","options","bag": _activate("close")
		"replace": _activate("choose")

func _pad_axis() -> Vector2:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(pads[0],JOY_AXIS_LEFT_X),Input.get_joy_axis(pads[0],JOY_AXIS_LEFT_Y))
	return v.limit_length() if v.length()>0.20 else Vector2.ZERO

func _pressed(button: int) -> bool:
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad,button):
			return true
	return false

func _move(dt: float, fire: bool, sprint: bool) -> Vector2:
	var v := _pad_axis()
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or _pressed(JOY_BUTTON_DPAD_LEFT): v.x-=1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or _pressed(JOY_BUTTON_DPAD_RIGHT): v.x+=1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _pressed(JOY_BUTTON_DPAD_UP): v.y-=1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or _pressed(JOY_BUTTON_DPAD_DOWN): v.y+=1
	if not v.is_zero_approx():
		goal_walk.clear()
		return v.limit_length()
	if not goal_walk.is_empty():
		var delta := game.fight.map.steer(game.fight.hero.pos,goal_walk)
		return (delta/Combat.STRIDE/game.fight.stride_length(dt,fire,sprint)).limit_length()
	return Vector2.ZERO

func _interact() -> void:
	if hud.mode!="play" or game.transition>0 or game.fight.dodge_left>0:
		return
	goal_walk.clear()
	var choice := game.interaction()
	var hp := game.fight.hero.hp
	game.interact()
	game.finish_action()
	match choice.get("action",""):
		"switch":
			if not game.run.is_key:
				guide.menu("need_key")
			elif choice.id==9 and game.run.lights.size()<3:
				guide.menu("need_stations")
		"lamp":
			if game.run.lanterns==3:
				guide.menu("lanterns")
		"loot":
			if game.fight.hero.hp>hp:
				guide.say("healed",3,12)
	_sounds()
	if not game.run.is_won:
		game._refresh_route(0)
		guide.follow(game,0)
	world.follow(0.01)
	_sync()

func _navigate(x: int, y: int) -> void:
	if hud.mode=="options" and x and hud.cursor<6:
		var id := hud.selected()
		if id.begins_with("vol_"):
			_activate(id.left(-1)+("+" if x>0 else "-"))
		return
	hud.navigate(x,y)
	if hud.mode=="choose" and hud.cursor<4:
		guide.menu("choose"+str(hud.selection))

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode==KEY_SPACE:
		if is_space_down and event.pressed:
			return
		is_space_down=event.pressed
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_LEFT_SHOULDER:
		if is_shoulder_down and event.pressed:
			return
		is_shoulder_down=event.pressed
	if event is InputEventJoypadMotion and absf(event.axis_value)>0.3:
		hud.is_pad=true
	if event is InputEventMouseMotion:
		hud.hover=hud.at(hud.to_local(event.position))
		return
	if event is InputEventMouseButton:
		hud.is_pad=false
		if card_delay>0 and event.pressed and hud.mode in ["cards","play"]:
			return
		if event.button_index==MOUSE_BUTTON_RIGHT:
			is_mouse_fire=event.pressed and hud.mode=="play"
		if event.button_index==MOUSE_BUTTON_LEFT:
			is_button_fire=false
			if not event.pressed:
				return
			var command := hud.at(hud.to_local(event.position))
			if command=="fire":
				is_button_fire=true
				tapped=true
			elif command!="":
				_activate(command)
			elif hud.mode=="play" and not hud.slots.is_empty():
				var position_on_map: Vector2 = world.camera+world.to_local(event.position)
				goal_walk=game.fight.map.path(game.fight.hero.pos,position_on_map)
		return
	if not event.is_pressed() or event.is_echo():
		return
	var key: int = 0
	var btn: int = -1
	if event is InputEventKey:
		key=event.keycode
		hud.is_pad=false
	elif event is InputEventJoypadButton:
		btn=event.button_index
		hud.is_pad=true
	else:
		return
	if key==KEY_F or key==KEY_F11:
		var full := DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if key==KEY_ESCAPE or btn==JOY_BUTTON_B or btn==JOY_BUTTON_START:
		_cancel()
		return
	if key==KEY_M or btn==JOY_BUTTON_BACK:
		if hud.mode in ["map","play"]:
			_activate("map" if hud.mode=="play" else "play")
		return
	if hud.mode=="map" and (key==KEY_J or btn==JOY_BUTTON_X):
		_activate("follow")
		return
	if hud.mode=="cards":
		if key==KEY_SPACE or card_delay>0:
			return
		if key in [KEY_1,KEY_2,KEY_3]:
			_activate("card"+str(key-KEY_1))
			return
	if (key==KEY_R or btn==JOY_BUTTON_RIGHT_STICK) and hud.mode in ["play","cards","help","lost","win"]:
		_activate("repeat")
		return
	if hud.mode=="play":
		if (key==KEY_T or btn==JOY_BUTTON_LEFT_STICK) and (guide.practice>0 or guide.current in Guide.INSTRUCTIONS):
			_activate("skip")
		elif key==KEY_SPACE or btn==JOY_BUTTON_LEFT_SHOULDER:
			_activate("dodge")
		elif key==KEY_H:
			_activate("help")
		elif key==KEY_K or btn==JOY_BUTTON_Y:
			_activate("cast")
		elif key==KEY_J or btn==JOY_BUTTON_X:
			tapped=true
		elif key==KEY_E or btn==JOY_BUTTON_A:
			_interact()
		return
	if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or btn==JOY_BUTTON_A:
		if last_switch!=Engine.get_process_frames():
			if hud.mode=="choose":
				_activate("go")
			elif hud.mode=="help" and hud.cursor<7:
				hud.cursor=posmod(hud.cursor+1,7)
				hud.chapter=hud.cursor
			else:
				_activate(hud.selected())
	elif key in [KEY_LEFT,KEY_A] or btn==JOY_BUTTON_DPAD_LEFT:
		_navigate(-1,0)
	elif key in [KEY_RIGHT,KEY_D] or btn==JOY_BUTTON_DPAD_RIGHT:
		_navigate(1,0)
	elif key in [KEY_UP,KEY_W] or btn==JOY_BUTTON_DPAD_UP:
		_navigate(0,-1)
	elif key in [KEY_DOWN,KEY_S] or btn==JOY_BUTTON_DPAD_DOWN:
		_navigate(0,1)

func _physics_process(dt: float) -> void:
	guide.tick(dt)
	if hud.mode=="cards" and is_card_prompt_due and guide.current=="":
		_card_prompt()
		if game.is_dirty:
			_save()
	card_delay=maxf(0,card_delay-dt)
	music.balance(game,hud.mode,dt,0.0 if hud.is_muted else hud.volumes.music/100.0,guide.player.playing)
	if hud.mode!="play":
		stick_repeat-=dt
		var stick := _pad_axis()
		if stick_repeat<=0 and stick.length()>0.62:
			hud.is_pad=true
			stick_repeat=0.24
			if absf(stick.x)>absf(stick.y):
				_navigate(signi(int(signf(stick.x))),0)
			else:
				_navigate(0,signi(int(signf(stick.y))))
		return
	var fire := tapped or Input.is_key_pressed(KEY_J) or _pressed(JOY_BUTTON_X) or is_mouse_fire or is_button_fire
	tapped=false
	var sprint := Input.is_key_pressed(KEY_SHIFT) or _pressed(JOY_BUTTON_RIGHT_SHOULDER)
	var step := dt*(0.21 if guide.practice>0 else 1.0)
	game.update(step,_move(step,fire,sprint),fire,sprint)
	_sounds()
	if game.fight.hero.hp>0:
		guide.follow(game,dt)
	_sync()
	world.follow(step)


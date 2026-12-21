extends "res://ui/expedition/panels.gd"

signal leave
signal select_story
signal effect(id: String)
signal say(id: String)
signal repeat_line
signal ending(story_id: int)

const World := preload("res://ui/world.gd")
var world := World.new()
var is_clicking := false
var is_tapped := false
var walk_action := ""
var repeat_left := 0.0
var move_goal := PackedVector2Array()
var locked := false
var phase_id := ""
var time_saved := 0.0
var walk_target := Vector2.INF
var walk_index := -1
var chapter_save := {}
var has_chapter := false
var has_campaign := false
var is_chapter_bad := false
var is_campaign_bad := false

func _ready() -> void:
	super._ready()
	world.art=art
	world.show_behind_parent=true
	add_child(world)
	world.hide()
	street.art=art
	street.show_behind_parent=true
	add_child(street)
	street.hide()

func _refresh(dt: float) -> void:
	var is_outside := run!=null and run.room==null and run.plan!=null
	if is_outside:
		world.follow_valley(run,dt,not world.visible)
	if run:
		street.run=run
		street.destination=walk_target if walk_action=="ground" else Vector2.INF
		street.refresh(world.camera,world.extent,elapsed_ui)
	world.visible=is_outside
	street.visible=run!=null

func _screen_to_ground(pt: Vector2) -> Vector2:
	return pt/world.scale+world.camera

func reset() -> void:
	hide()
	world.hide()
	world.valley=null
	street.hide()
	street.run=null
	run=null
	street.room_texture=null
	street.room_id=-1
	overlay=""
	stack.clear()
	slots.clear()
	_clear_keys()
	guide_line=""
	error=""
	is_stored=false
	is_bad=false
	is_saved=false
	notice_left=0
	show_hint=0
	phase_id=""
	cursor=0
	saved=Journey.read(save_path)
	chapter_save=Journey.read(save_path+".chapter")
	has_campaign=_can_resume(saved,false)
	has_chapter=_can_resume(chapter_save,true)
	is_campaign_bad=not has_campaign and Journey.exists(save_path) and saved.get("phase","") not in ["lost","won"]
	is_chapter_bad=not has_chapter and Journey.exists(save_path+".chapter") and chapter_save.get("phase","") not in ["lost","won"]
	is_stored=has_campaign or has_chapter
	is_bad=is_campaign_bad or is_chapter_bad

func _can_resume(data: Dictionary, is_chapter: bool) -> bool:
	if not data.has("state"):
		return false
	var temp := Run.new()
	if not temp.restore(Progress.unpack(data)):
		return false
	return is_chapter==(temp.tale!=null and not temp.tale.is_series)

func prepare(hero: int, id: int, series := false) -> void:
	chosen=hero
	story=id
	is_series=series
	is_stored=has_campaign if series else has_chapter
	is_bad=is_campaign_bad if series else is_chapter_bad
	is_family=true
	show()
	_switch("setup")

func resume_saved(single := false) -> bool:
	var fresh := Run.new()
	var is_chapter := single or (not has_campaign and has_chapter)
	if not fresh.restore(Progress.unpack(chapter_save if is_chapter else saved)):
		return false
	run=fresh
	is_series=run.tale!=null and run.tale.is_series
	chosen=run.kit.hero_id
	story=run.story
	is_family=run.is_family
	show()
	_switch("")
	time_saved=run.elapsed
	say.emit(run.scene.voice() if run.is_showing() else "resume")
	return true

func _new(is_retry := false) -> void:
	var past := []
	var is_legacy := run!=null and run.tale==null
	if is_retry:
		past=run.tale.past
		story=run.story
	elif is_series:
		story=0
	var number := run.seed_value if is_retry else (randi_range(1,999999999) if seed_text.is_empty() else int(seed_text))
	seed_text=""
	run=Run.new(story,chosen,is_family,number)
	if is_legacy:
		run.choose(0)
	else:
		run.begin_chapter(is_series,past)
	is_stored=false
	is_bad=false
	time_saved=0
	_switch("")
	save()

func _clear_keys() -> void:
	is_clicking=false
	is_tapped=false
	walk_action=""
	move_goal.clear()
	walk_index=-1
	walk_target=Vector2.INF
	if run:
		run.is_following=false
		run.is_walking_to_site=false
		run.is_visiting=false
		run.is_in_transit=false
		run.travel_speed=0

func _switch(page: String) -> void:
	overlay=page
	station_legs.clear()
	if page=="map" and run and run.phase=="walk" and run.plan.is_station:
		station_legs=run.station_route(run.stop)
	phase_id=run.phase if run else ""
	since=0
	slots.clear()
	cursor=0
	card_cursor=0
	hover=""
	_clear_keys()
	_refresh(0.0)
	queue_redraw()

func open_page(page: String) -> void:
	stack.append(overlay)
	_switch(page)

func back() -> void:
	if not stack.is_empty():
		_switch(stack.pop_back())
	elif overlay=="manual" and not run:
		home()
	elif overlay=="setup":
		reset()
		select_story.emit()
	elif run and run.phase in ["won","lost"]:
		home()
	elif run and run.phase=="fight" and run.battle.is_aiming:
		run.battle.is_aiming=false
	elif run:
		open_page("pause")

func home() -> void:
	if save():
		reset()
		leave.emit()

func save() -> bool:
	if not run:
		return true
	var is_ending := run.phase=="won" or run.phase=="arrival" and run.tale!=null and run.tale.is_series
	var path := save_path+".chapter" if run.tale and not run.tale.is_series else save_path
	var pending := run
	# 标准模式从本章开头重来，关掉游戏也不会丢掉之前的章节。
	if run.phase=="lost" and not run.is_family and run.tale:
		pending=Run.new(run.story,run.kit.hero_id,false,run.seed_value)
		pending.begin_chapter(run.tale.is_series,run.tale.past)
	if is_ending and not Progress.record(best_path,run) or not Progress.store(path,pending):
		if overlay!="save_error":
			open_page("save_error")
		return false
	is_saved=true
	run.is_dirty=false
	time_saved=run.elapsed
	return true

func focus_lost() -> void:
	_clear_keys()
	if run and screen() in ["walk","fight","inside","arrival"]:
		open_page("pause")
	if run:
		save()

func _sync() -> void:
	if not run:
		return
	if run.is_showing() and walk_action!="":
		_clear_keys()
	if run.scene_sound!="":
		effect.emit(run.scene_sound)
		run.scene_sound=""
	# 街上的交接演完后原地换章，同一座镇、同一位家人。仅末班车播放全屏结局。
	if run.phase=="won" and run.tale and run.tale.is_series and run.story<4:
		var previous := run
		previous.tale.remember(previous.kit,previous.focus(),previous.elapsed,previous.kills,previous.retries)
		var carry: Dictionary=previous.tale.past[-1]
		carry.cleared=previous.cleared.duplicate()
		carry.repaired=previous.repaired.duplicate()
		carry.discovered=previous.discovered.duplicate()
		carry.visited=previous.visited.duplicate()
		carry.opened=previous.opened.duplicate()
		carry.treasures=previous.treasures.duplicate()
		carry.boxes=previous.caches.duplicate(true)
		carry.cart=previous.is_cart_moved
		carry.latch=previous.is_latch_open
		story=previous.story+1
		run=Run.new(story,previous.kit.hero_id,previous.is_family,previous.seed_value,previous.town)
		run.begin_chapter(true,previous.tale.past)
		run.walker.face=previous.battle.hero.face
		time_saved=0
	if run.battle:
		for id in run.battle.sounds:
			effect.emit(id)
		run.battle.sounds.clear()
		if run.battle.voice!="":
			say.emit(run.battle.voice)
			run.battle.voice=""
	if run.voice!="":
		say.emit(run.voice)
		run.voice=""
	var changed := phase_id!=run.phase
	if run.phase in ["walk","inside"] and not run.is_working() and run.card_sets.is_empty():
		card_cursor=0
	if run.phase=="walk" and walk_action!="" and (run.is_working() or walk_action=="site" and walk_target!=run.destination()):
		_clear_keys()
		card_cursor=0
	if changed:
		_switch("")
		if run.phase=="walk" and not run.card_sets.is_empty():
			effect.emit("tower-chime")
		elif run.phase=="lost":
			effect.emit("life-lost")
	if run.is_dirty or run.elapsed-time_saved>=12.0:
		if not save():
			return
	if changed and run.phase=="won":
		hide()
		ending.emit(story)

func _goto(pt: Vector2, action := "ground", index := -1) -> void:
	_clear_keys()
	if not pt.is_finite():
		return
	match screen():
		"walk":
			if run.tale and not Run.Tale.accessible(run.story,pt):
				run.announce("这儿还没开放。先"+run.plan.task()+"，再和家人往前走。")
				return
			move_goal=run.town.path(run.outside,pt)
		"inside": move_goal=run.room.path(run.position_inside,pt)
		"fight":
			if run.battle.is_cleared:
				move_goal=run.town.path(run.focus(),pt)
			else:
				move_goal=run.battle.field.path(run.battle.hero.pos,pt)
	if move_goal.is_empty():
		run.announce("从另一边绕过去试试。")
		return
	walk_action=action
	walk_index=index
	walk_target=pt
	var leaves_task := run.is_working() and action in ["visit","zone","cache","ground"]
	if leaves_task:
		run.tale.is_playing=false
		run.is_dirty=true
	run.is_following=action in ["site","visit","zone","cache"]
	run.is_visiting=leaves_task or action in ["visit","zone","cache"]
	run.is_walking_to_site=action=="site"

func _follow() -> void:
	match screen():
		"walk":
			if not run.card_sets.is_empty():
				run.announce("按 1 或 2 选个打法。" if run.is_forging() else "挑一份本领，按 1、2 或 3 就行。")
			elif run.is_following:
				_clear_keys()
			elif run.can_help():
				run.announce(key("按 E ","按 X ")+run.help_action()+"。")
			else:
				_goto(run.destination(),"site",run.plan.room)
		"inside":
			if run.is_making_way():
				run.announce(key("用方向键走到右边脚印上，也可以点脚印。","推左摇杆走到右边脚印上。"))
			elif run.has_story_job() and run.can_interact_inside():
				run.announce(key("按 E ","按 X ")+run.house_action()+"。")
			elif run.has_errand(run.room_id):
				_goto(run.inside_goal(),"house")
			else:
				_goto(run.room.front,"front")
		"fight":
			if run.battle.is_cleared:
				_finish()
			elif run.plan.is_tower and not run.battle.is_failed and not run.battle.is_defended:
				var field := run.battle.field
				if not field.in_ring(run.battle.hero.pos):
					_goto(field.guard_spot(run.battle.hero.pos))

func _interact() -> void:
	if not run:
		return
	if screen()=="fight":
		if run.near_box() or not run.battle.is_cleared and run.near_machine():
			_clear_keys()
			run.interact()
		elif run.battle.is_cleared and run.battle.field.chest!=Vector2.ZERO and not run.battle.is_box_open:
			_goto(run.battle.field.chest,"box")
		elif run.battle.is_cleared:
			_finish()
		elif run.beside_machine():
			if run.plan.is_boss and run.story==1:
				run.battle.message("等红圈盖住金钟。",0.55)
		elif run.battle.machine!=Vector2.ZERO and run.battle.charge_cd<=0:
			_goto(run.battle.machine,"lever")
		return
	run.select_near_station()
	if not run.nearby().is_empty():
		_clear_keys()
		var step := run.tale.step if run.tale else -1
		var stage := run.stage
		run.interact()
		if run.tale and (run.stage!=stage or run.tale.step!=step):
			effect.emit("flower" if run.stage==stage else "checkpoint")
	elif screen()=="inside":
		_follow()
	elif screen()=="walk":
		if run.tale and not run.tale.points.is_empty() and (walk_action=="site" or run.tale.step>0):
			if run.plan.activity=="cross":
				run.announce("朝脚印慢慢走，到了再牵好手。")
			else:
				run.announce("再近一点，就可以"+run.help_action()+"了。")
			return
		for i in run.caches.size():
			var chest: Dictionary=run.caches[i]
			if not chest.open and run.outside.distance_to(chest.at)<702:
				_goto(chest.at,"cache",i)
				return
		run.announce("靠近门口或红箱再试试。")

func _finish() -> void:
	if screen()!="fight" or not run.battle.is_cleared:
		return
	if run.battle.can_finish():
		_clear_keys()
		run.exit_field()
	else:
		_goto(run.battle.field.goal,"finish")

func _arrived() -> bool:
	match walk_action:
		"site","visit":
			if walk_index<0:
				return run.can_help()
			return run.door_time<=0 and run.outside.distance_to(walk_target)<70
		"cache": return run.nearby().get("id")=="chest" and run.nearby().index==walk_index
		"front","side": return run.door_time<=0 and run.position_inside.distance_to(walk_target)<88
		"inside_box": return run.nearby().get("id")=="inside_box"
		"house": return run.can_interact_inside()
		"box": return run.near_box()
		"lever": return run.beside_machine()
		"finish": return run.battle.can_finish()
	return false

func _arrive() -> void:
	var command := walk_action
	var id := walk_index
	var is_side := id>=0 and command=="visit" and walk_target==run.town.back_doors[id]
	_clear_keys()
	match command:
		"site","visit":
			if id>=0:
				run._enter_house(id,is_side)
		"finish": run.exit_field()
		"front","side": run._exit_house(command=="side")
		"house":
			if not run.has_story_job():
				run.interact()
		"lever":
			if run.near_machine():
				run.battle.use_machine()
		_: run.interact()

func _mark(index: int) -> void:
	if not run.card_sets.is_empty() or run.is_working():
		return
	_clear_keys()
	run.mark(index)
	if index==run.stop:
		run.announce(run.active_site().name+"　"+run.plan.task(),1.9)

func _map_action(action: String) -> void:
	var parts := action.split("/")
	var id := int(parts[1])
	if run.phase!="walk" or run.is_showing() or not run.card_sets.is_empty():
		return
	if parts[0]=="target":
		run.mark(id)
	stack.clear()
	_switch("")
	match parts[0]:
		"target": _follow()
		"visit": _goto(C.door(id),"visit",id)
		"zone":
			if run.tale and run.plan.is_station:
				for i in run.sites.size():
					if run.sites[i].station==id:
						run.mark(i)
						_follow()
						return
			_goto(run.town.safe(C.zone(id)),"zone")
		"cache":
			if id in range(run.caches.size()) and not run.caches[id].open:
				var action_here := run.nearby()
				if action_here.get("id","")=="chest" and action_here.index==id:
					run.interact()
				else:
					_goto(run.caches[id].at,"cache",id)

func _execute(action: String, axis: Vector2) -> void:
	if action=="skip":
		if run.scene and run.scene.age>=0.75:
			say.emit("")
		run.skip_scene()
		return
	if action.begins_with("answer"):
		if not run.is_working() or run.door_time>0:
			return
		var index := int(action.trim_prefix("answer"))
		var activity := run.work_kind()
		var step := run.tale.step
		run.answer(index)
		if activity in ["chime","bell"]:
			effect.emit("tower-chime" if index==0 else "flower")
		elif run.tale.step!=step or not run.is_working():
			effect.emit("flower" if run.is_working() else "checkpoint")
		else:
			effect.emit("block")
		slots.clear()
		hover=""
		if not run.is_working():
			card_cursor=0
		return
	if action.begins_with("pick"):
		run.choose(int(action.trim_prefix("pick")))
		slots.clear()
		hover=""
		return
	if "/" in action:
		_map_action(action)
		return
	match action:
		"follow": _follow()
		"compass","beacon":
			# 看红箱或顺路拜访时，点任务标记直接回主线。
			if run.is_visiting:
				_clear_keys()
			if not run.is_following:
				_follow()
		"weapon": run.switch_weapon()
		"next":
			var order := _site_order()
			_mark(order[(order.find(run.stop)+1)%order.size()])
		"mode": is_family=not is_family
		"start":
			if is_stored or is_bad:
				open_page("confirm")
			else:
				_new()
		"replace":
			stack.clear()
			_new()
		"retry":
			if run.phase=="lost" and run.is_family:
				run.retry()
			else:
				_new(run.phase=="lost" and run.tale!=null)
		"pause","manual","journal","map","ledger": open_page(action)
		"replay":
			hide()
			ending.emit(story)
		"home": home()
		"back": back()
		"guide":
			stack.clear()
			_switch("")
			show_hint=3
		"interact": _interact()
		"finish": _finish()
		"dodge":
			_clear_keys()
			run.battle.evade(axis)
		"cast": Battle.Weapons.cast(run.battle)
		"use":
			if run.battle:
				run.battle.use_item()
			elif run.kit.pocket=="糯米饭" and run.kit.hp<run.kit.maximum():
				run.kit.heal(25)
				run.kit.use_first()
				run.is_dirty=true
			elif run.kit.pocket!="":
				run.announce("遇到追兵再用"+run.kit.pocket+"吧。")
		"reroll":
			if run.prize=="skill" or not run.is_forging() and run.draft_at>=0:
				run.reroll()
				_switch("")
		"save_again":
			if save():
				back()
				if run.phase=="won":
					hide()
					ending.emit(story)

func act(action: String, axis := Vector2.ZERO) -> void:
	if action=="" or locked:
		return
	if run and run.is_showing() and overlay=="" and action not in ["skip","back","pause","home"]:
		return
	if action.begins_with("pick") and run and run.phase=="walk" and run.scene_time>2.83:
		return
	if since<0.22 and (action.begins_with("pick") or action in ["replace","retry","fresh","reroll","finish"]):
		return
	locked=true
	var before := screen()
	_execute(action,axis)
	if visible:
		_sync()
		if screen()!=before and screen() not in ["lost","won","draft"]:
			effect.emit("block")
	locked=false
	queue_redraw()

func _mouse(event: InputEventMouseButton) -> void:
	var pt := to_local(event.position)
	if not event.pressed:
		is_clicking=false
		return
	if event.button_index==MOUSE_BUTTON_RIGHT and screen()=="fight":
		is_clicking=true
		is_tapped=true
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	var id := hit(pt)
	if id=="fire":
		is_clicking=true
		is_tapped=true
	elif id!="":
		act(id)
	elif run and run.is_showing():
		return
	elif screen()=="walk":
		var ground := _screen_to_ground(pt)
		if run.tale and not run.tale.points.is_empty() and ground.distance_to(run.destination()-Vector2(0,40))<102:
			if run.can_help():
				act("interact")
			else:
				_follow()
			return
		for i in run.caches.size():
			var c: Dictionary=run.caches[i]
			if not c.open and ground.distance_to(c.at-Vector2(0,47))<79:
				_goto(c.at,"cache",i)
				return
		for i in C.HOUSES.size():
			if ground.distance_to(C.door(i)-Vector2(0,56))<93:
				_goto(C.door(i),"visit",i)
				return
			if ground.distance_to(run.town.back_doors[i])<53:
				_goto(run.town.back_doors[i],"visit",i)
				return
		for i in run.sites.size():
			var spot: Vector2=run.sites[i].at
			if ground.distance_to(spot-Vector2(0,69))<104:
				_mark(i)
				if i==run.stop and not run.is_working():
					_follow()
				return
		_goto(ground)
	elif screen()=="fight":
		var b := run.battle
		pt=_screen_to_ground(pt)
		if b.field.chest!=Vector2.ZERO and not b.is_box_open and pt.distance_to(b.field.chest-Vector2(0,40))<62 and (not b.plan.is_tower or b.is_defended):
			_goto(b.field.chest,"box")
		elif b.is_cleared and b.field.goal!=Vector2.ZERO and pt.distance_to(b.field.goal-Vector2(0,34))<68:
			_finish()
		elif not b.is_cleared and b.machine!=Vector2.ZERO and pt.distance_to(b.machine-Vector2(0,40))<58:
			_goto(b.machine,"lever")
		else:
			_goto(pt)
	elif screen()=="inside":
		var map_pos := (pt+Vector2(0,70))/0.875
		if run.is_making_way() and map_pos.distance_to(run.inside_goal())<104:
			_goto(run.inside_goal())
		elif run.has_story_job() and not run.is_making_way() and map_pos.distance_to(run.inside_goal()-Vector2(0,72))<140:
			if run.can_interact_inside():
				act("interact")
			else:
				_follow()
		elif run.room.chest.is_finite() and run.room_id not in run.opened and map_pos.distance_to(run.room.chest-Vector2(0,47))<85:
			_goto(run.room.chest,"inside_box")
		elif map_pos.distance_to(run.room.front)<75:
			_goto(run.room.front,"front")
		elif map_pos.distance_to(run.room.side)<75:
			_goto(run.room.side,"side")
		elif not run.is_making_way() and run.has_errand(run.room_id) and map_pos.distance_to(run.room.loot)<135:
			_goto(run.room.loot,"house")
		else:
			_goto(map_pos)

func navigate(delta: int) -> void:
	if slots.size()>0:
		cursor=posmod(cursor+delta,slots.size())
		hover=""

func handle(event: InputEvent, axis: Vector2) -> void:
	if event is InputEventMouseMotion:
		hover=hit(to_local(event.position))
		return
	if event is InputEventMouseButton:
		is_pad=false
		_mouse(event)
		return
	if not event.is_pressed() or event.is_echo():
		return
	var k := 0
	var pad := -1
	if event is InputEventKey:
		k=event.keycode
		is_pad=false
	elif event is InputEventJoypadButton:
		pad=event.button_index
		is_pad=true
	else:
		return
	var mode := screen()
	if k==KEY_ESCAPE or pad==JOY_BUTTON_START or pad==JOY_BUTTON_B and mode not in ["fight","walk"]:
		act("back")
		return
	if run and run.is_showing() and overlay=="":
		if k in [KEY_ENTER,KEY_KP_ENTER] or pad==JOY_BUTTON_A:
			act("skip")
		return
	if k==KEY_M or pad==JOY_BUTTON_BACK:
		if mode in ["journal","map","ledger"]:
			act("back")
		elif mode in ["walk","fight","inside","pause"]:
			act("map")
		return
	if k==KEY_H:
		if mode=="manual":
			act("back")
		elif mode not in ["save_error","confirm"]:
			act("manual")
		return
	if k==KEY_R or pad==JOY_BUTTON_RIGHT_STICK:
		if mode=="won":
			act("replay")
		else:
			repeat_line.emit()
		return
	if mode in ["walk","inside"] and run.is_working():
		var count: int=Run.Tale.WORK[run.work_kind()].buttons.size()
		if k in [KEY_1,KEY_2,KEY_3]:
			act("answer"+str(k-KEY_1))
		elif k in [KEY_LEFT,KEY_RIGHT] or pad in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			card_cursor=posmod(card_cursor+(-1 if k==KEY_LEFT or pad==JOY_BUTTON_DPAD_LEFT else 1),count)
			hover=""
		elif pad==JOY_BUTTON_A or k in [KEY_ENTER,KEY_KP_ENTER]:
			act("answer"+str(card_cursor%count))
		return
	if mode in ["walk","inside","fight"] and run.tale and (k==KEY_TAB or pad in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]):
		act("weapon")
		return
	if mode=="walk" and not run.card_sets.is_empty():
		if k>=KEY_1 and k<KEY_1+run.card_sets.size():
			act("pick"+str(k-KEY_1))
			return
		if k==KEY_Q or pad==JOY_BUTTON_LEFT_STICK:
			act("reroll")
			return
		if k in [KEY_LEFT,KEY_RIGHT] or pad in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			card_cursor=posmod(card_cursor+(-1 if k==KEY_LEFT or pad==JOY_BUTTON_DPAD_LEFT else 1),run.card_sets.size())
			hover=""
			return
		if pad==JOY_BUTTON_A or k in [KEY_ENTER,KEY_KP_ENTER]:
			act("pick"+str(card_cursor))
		return
	if mode in ["walk","inside","fight"]:
		if k==KEY_E or pad==JOY_BUTTON_X:
			act("interact")
		elif k in [KEY_ENTER,KEY_KP_ENTER] or pad==JOY_BUTTON_A:
			act("follow")
		elif mode!="fight" and k==KEY_Q:
			act("use")
		elif mode=="walk" and (k==KEY_SPACE or pad==JOY_BUTTON_B) and run.dash_cd<=0:
			_clear_keys()
			run.dash_axis=axis.normalized() if axis!=Vector2.ZERO else run.walker.face
			run.dash_left=0.18
			run.dash_cd=0.85
		elif mode=="walk" and (k==KEY_N or k==KEY_TAB or pad==JOY_BUTTON_Y):
			act("next")
		elif mode=="fight":
			if k==KEY_SPACE or pad in [JOY_BUTTON_B,JOY_BUTTON_LEFT_SHOULDER]:
				act("dodge",axis)
			elif k==KEY_K or pad==JOY_BUTTON_Y:
				act("cast")
			elif k==KEY_Q or pad==JOY_BUTTON_LEFT_STICK:
				act("use")
			elif k==KEY_J:
				is_tapped=true
		return
	if mode in ["house","swap"] and k>=KEY_1 and k<=KEY_4:
		act("pick"+str(k-KEY_1))
		return
	if k in [KEY_ENTER,KEY_KP_ENTER] or pad==JOY_BUTTON_A:
		act(selected())
	elif k in [KEY_LEFT,KEY_UP,KEY_A,KEY_W] or pad in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP]:
		navigate(-1)
	elif k in [KEY_RIGHT,KEY_DOWN,KEY_D,KEY_S] or pad in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]:
		navigate(1)

func _direction(dt: float, sprint: bool) -> Vector2:
	var segment: Vector2
	var speed := run.kit.speed()*(1.38 if sprint else 1.0)
	match run.phase:
		"walk":
			segment=run.town.steer(run.outside,move_goal)/Field.PLANE
			if run.is_following:
				run.travel_speed=run.kit.speed()*1.85
				run.is_in_transit=false
			speed=run.world_speed(sprint)
		"inside": segment=run.room.steer(run.position_inside,move_goal)/Vector2(1,0.7)
		"fight":
			if run.battle.is_cleared:
				segment=run.town.steer(run.focus(),move_goal)/Field.PLANE
			else:
				segment=run.battle.field.steer(run.battle.hero.pos,move_goal)/Field.PLANE
	if move_goal.is_empty():
		if walk_action not in ["site","visit","front","side"] or run.door_time<=0:
			_clear_keys()
	return (segment/maxf(0.001,speed*dt)).limit_length()

func advance(dt: float, axis: Vector2, held: bool, sprint: bool) -> void:
	since+=dt
	notice_left=maxf(0,notice_left-dt)
	elapsed_ui+=dt
	queue_redraw()
	var mode := screen()
	if mode not in ["walk","inside","fight","arrival"]:
		repeat_left-=dt
		if axis.length()>0.65 and repeat_left<=0:
			navigate(1 if (axis.x if absf(axis.x)>absf(axis.y) else axis.y)>0 else -1)
			repeat_left=0.23
		return
	show_hint=maxf(0,show_hint-dt)
	if run.is_showing():
		run.update(dt,Vector2.ZERO,false,false)
		_sync()
		if visible:
			_refresh(dt)
		return
	var direction := axis
	if (run.is_working() or not run.card_sets.is_empty()) and (Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT)) and not Input.is_key_pressed(KEY_A) and not Input.is_key_pressed(KEY_D):
		direction.x=0
	if not axis.is_zero_approx() and walk_action!="":
		_clear_keys()
	if walk_action!="" and _arrived():
		_arrive()
	elif mode!="arrival":
		if not move_goal.is_empty():
			direction=_direction(dt,sprint)
		var is_fighting := run.battle!=null and not run.battle.is_cleared
		run.update(dt,direction,held or is_clicking or is_tapped,sprint)
		if is_fighting and run.battle and run.battle.is_cleared:
			_clear_keys()
	else:
		run.update(dt,Vector2.ZERO,false,false)
	is_tapped=false
	_sync()
	if visible:
		_refresh(dt)

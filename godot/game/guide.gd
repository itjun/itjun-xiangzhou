extends RefCounted

const Lines := preload("res://game/lines.gd")
const Game := preload("res://game/adventure.gd")
const C := preload("res://game/catalog.gd")
const Stories := preload("res://game/stories.gd")
const KEYS := {
	"tower":["J","X"],"crate":["J","X"],
	"move":["方向键 / WASD","左摇杆"], "run":["Shift","右肩"], "attack":["J","X"],
	"roll":["方向 + 空格","方向 + 左肩"], "aim":["K","Y"], "cast":["K","Y"],
	"cancel":["Esc","B"],"map":["M","视图"],"house":["E","A"],"switch":["E","A"],
	"latch":["E","A"],"cart":["E","A"],"valve":["E","A"],"hay":["E","A"],
	"chest":["E","A"],"train":["E","A"],"key":["M","视图"],"lamp":["E","A"]
}
const DANGER := ["rush","stomp","echo","exposed","roll"]
const INSTRUCTIONS := ["move","run","attack","roll","aim","cast","cancel","map","replay","inside","house"]
var player := AudioStreamPlayer.new()
var voice_folder := "res://sound/guide"
var is_testing := false
var current := ""
var previous := ""
var remaining := 0.0
var priority := -1
var time := 0.0
var practice := 0.0
var cooldowns := {}
var waiting := []
var last_zone := -1
var room := -1
var lights := 0
var is_key := false
var is_fair := false
var is_boss := false
var is_in_wave := false
var wave := -1
var last_dodge := 0
var has_key_drop := false
var last_bridge := -1
var last_direction := Vector2.ZERO
var previous_command := ""
var is_reinforced := false
var is_focused := true
var shields := 0
var is_revived := false
var travel_time := 0.0
var next_chat := 0.0
var last_emergency := ""
var last_seen := {}
var last_chapter := 0
var was_defending := false
var was_casting := false
var was_on_river := false

func stop() -> void:
	player.stop()
	remaining=0
	priority=-1
	current=""

func reset(game: Game, is_retry := false) -> void:
	stop()
	waiting.clear()
	cooldowns.clear()
	last_seen.clear()
	time=0
	was_on_river=false
	practice=0
	last_dodge=game.fight.dodge_count
	room=game.room_id
	last_bridge=-1
	last_zone=game.zone
	last_direction=Vector2.ZERO
	previous_command=""
	is_reinforced=false
	last_emergency=""
	has_key_drop=false
	was_casting=false
	travel_time=0
	next_chat=7
	wave=-1
	is_in_wave=false
	lights=game.run.lights.size()
	is_key=game.run.is_key
	is_fair=game.run.is_fair
	is_boss=game.run.is_boss
	shields=game.run.shields
	is_revived=game.run.growth.is_revived
	last_chapter=game.run.chapter
	was_defending=false
	var intro := "welcome" if game.run.story==Stories.TRAIN else "step%d%d"%[game.run.story,last_chapter]
	say("back" if is_retry else ("resume" if game.run.elapsed>0 else intro),2)

func say(id: String, rank := 1, interval := 0.0) -> bool:
	if not Lines.TEXT.has(id) or rank<priority or time<cooldowns.get(id,-1):
		return false
	if interval>0:
		cooldowns[id]=time+interval
	stop()
	current=id
	previous=id
	priority=rank
	remaining=maxf(1.55,Lines.TEXT[id].length()*0.22+0.55)
	if not is_testing:
		var path := voice_folder.path_join(id+".mp3")
		if ResourceLoader.exists(path):
			player.stream=load(path)
			remaining=maxf(remaining,player.stream.get_length()+0.24)
			if player.volume_db> -60 and is_focused:
				player.play()
	return true

func repeat() -> void:
	if previous!="":
		cooldowns.erase(previous)
		say(previous,priority)

func key(is_pad: bool) -> String:
	return KEYS[current][int(is_pad)] if KEYS.has(current) else ""

func tick(dt: float) -> void:
	time+=dt
	practice=maxf(0,practice-dt)
	if remaining>0:
		remaining-=dt
		if remaining<=0:
			stop()

func skip(game: Game) -> void:
	game.run.growth.is_skipped=true
	game.is_dirty=true
	practice=0
	stop()
	waiting.clear()

func is_feedback() -> bool:
	return current.begins_with("skill") or current in ["nice_roll","key","revive","won_boss","fair"]

func menu(id: String) -> void:
	stop()
	if id!="":
		say(id,2)

func _lesson(game: Game,id: String,rank := 0) -> bool:
	var g := game.run.growth
	if id in g.lessons or g.is_skipped or not say(id,rank):
		return false
	g.lessons.append(id)
	game.is_dirty=true
	return true

func map_opened(game: Game) -> void:
	if game.stage<0 and not game.fight.guard.active() and game.run.growth.defended.size()<game.plan.towers.size():
		_lesson(game,"tower_map",1)

func _queue(id: String) -> void:
	if not id in waiting:
		waiting.append(id)

func _warn(game: Game) -> bool:
	var f := game.fight
	for z in f.enemies:
		if not z.is_awake or z.hp<=0:
			continue
		if z.kind=="boss":
			var id := ""
			if z.windup>0:
				id=z.attack_kind
			elif z.expose>1.5:
				id="exposed"
			if id!="" and id!=last_emergency:
				last_emergency=id
				say(id,6,1.0)
				return true
			last_emergency=id
		elif z.windup>0 and z.pos.distance_to(f.hero.pos)<440:
			if z.aim.distance_to(f.hero.pos)<128 and _lesson(game,"roll",5):
				practice=3
				f.invulnerable=maxf(f.invulnerable,1.4)
				return true
			if z.kind in ["orange","frog","runner"] and current=="":
				_lesson(game,z.kind,1)
		elif z.kind in ["drum","door"] and current=="" and z.pos.distance_to(f.hero.pos)<430:
			_lesson(game,z.kind,1)
	return false

func _progress(game: Game) -> void:
	var run := game.run
	var guard := game.fight.guard
	if guard.active():
		if not was_defending:
			was_defending=true
			waiting.clear()
			say(["life","attack_tower","conquest"][guard.kind],4)
		if guard.outside>0.15:
			say("outside",5,5)
		elif guard.hp<guard.maximum*0.33:
			say("weak",4,12)
		elif current=="" and guard.progress()>=0.24 and guard.progress()<0.65:
			_lesson(game,"ring_progress",1)
	elif was_defending:
		was_defending=false
		if guard.result in ["abandoned","fallen"]:
			say(guard.result,4)
	if last_chapter!=run.chapter:
		last_chapter=run.chapter
		waiting.clear()
		say("step%d%d"%[run.story,last_chapter],4)
	if game.key_pos.is_finite() and not has_key_drop:
		has_key_drop=true
		say("key_drop",3)
	if is_key!=run.is_key:
		is_key=run.is_key
		say("key",3)
	if run.story==Stories.TRAIN and lights!=run.lights.size():
		lights=run.lights.size()
		_queue({4:"windmill",5:"clock",7:"water"}[run.lights[-1]])
		if lights==3:
			_queue("all_lit")
	if is_fair!=run.is_fair:
		is_fair=run.is_fair
		say("fair",4)
	if is_boss!=run.is_boss:
		is_boss=run.is_boss
		say("won_boss",6)
	if game.stage==11 and wave==-1:
		say("boss",3)
	if game.stage==11 and game.fight.is_called and not is_reinforced:
		is_reinforced=true
		say("reinforcements",4)
	if game.is_paused_wave and is_in_wave:
		say("paused",2,18)
	is_in_wave=game.stage>=0 and not game.is_paused_wave
	if is_in_wave and wave!=game.wave and game.stage!=11:
		if game.wave==0:
			if run.story!=Stories.TRAIN and run.chapter==game.plan.points.size()-1:
				say("leader"+str(run.story),4)
			else:
				say("started",2)
		elif current!="rest":
			say("again",2)
	if is_in_wave and game.rest>2.5:
		say("rest",2,12)
	wave=game.wave if game.stage>=0 else -1
	if room!=game.room_id:
		practice=0
		room=game.room_id
		previous_command=""
		waiting.clear()
		if room>=0:
			if room==17 and is_boss:
				say("train",3)
			elif room not in run.supplies and (room!=17 or run.story==Stories.TRAIN):
				_lesson(game,"home"+str(room),3)
		else:
			stop()
	if game.zone!=last_zone and room<0:
		last_zone=game.zone
	if shields>game.run.shields:
		say("shield",2,14)
	shields=game.run.shields
	if is_revived!=run.growth.is_revived:
		is_revived=true
		say("revive",4)
	if game.fight.hero.hp<=game.fight.hero.maximum*0.30 and game.fight.time-game.fight.last_hurt<0.13:
		say("critical",3,28)
	if game.fight.dodge_count!=last_dodge:
		last_dodge=game.fight.dodge_count
		if "roll" not in run.growth.lessons:
			run.growth.lessons.append("roll")
			game.is_dirty=true
		practice=0
		if current=="roll":
			stop()
			_lesson(game,"nice_roll",2)
	if game.fight.skill_time>0 and not was_casting:
		if current in ["cast","aim","cancel"]:
			stop()
		_lesson(game,"skill"+str(run.hero_id),2)
	was_casting=game.fight.skill_time>0

func _interact_hint(game: Game) -> void:
	var command: String = game.interaction().get("action","")
	if command!=previous_command:
		if current in ["house","switch","latch","cart","valve","hay","lamp"] and previous_command!="":
			stop()
		previous_command=command
	if command!="" and current=="":
		match command:
			"enter": _lesson(game,"house")
			"switch": _lesson(game,"switch")
			"latch","cart","valve","lamp": _lesson(game,command)
			"push": _lesson(game,"hay")
			"chest": _lesson(game,"chest")
			"win": say("train",1,25)

func _navigation(game: Game) -> void:
	var f := game.fight
	var here := f.hero.pos
	if current!="" or is_in_wave:
		return
	if game.is_blocked:
		say("blocked",1,30)
		return
	if room>=0:
		if room==17:
			return
		if game.has_chest():
			_lesson(game,"chest")
		elif room in game.run.supplies:
			_lesson(game,"exit")
		elif f.enemies.any(func(z):return z.pos.distance_to(here)<170):
			_lesson(game,"follow")
		else:
			_lesson(game,"inside")
		return
	if game.run.story==Stories.TRAIN and game.zone==0 and game.encountered.has(0) and not is_key and not has_key_drop and _lesson(game,"pot",2):
		return
	if here.distance_to(game.town.devices.bell)<395 and _lesson(game,"bell"):
		return
	if not game.run.supplies.has(2) and here.distance_to(game.town.movable.garden)<280 and _lesson(game,"garden"):
		return
	if game.bridge>=0 and last_bridge!=game.bridge:
		last_bridge=game.bridge
		var b: Array = C.BRIDGES[game.bridge]
		var v := C.world(b[0],b[1])-here
		var id := "bridge"
		if absf(v.x)>absf(v.y):
			id="bridge_right" if v.x>0 else "bridge_left"
		say(id,1,22)
		return
	last_bridge=game.bridge
	var map_pos := here/C.SCALE
	var is_near_river := absf(map_pos.x-C.river_x(map_pos.y))<C.river_half(map_pos.y)+9 and game.bridge<0
	if is_near_river and not was_on_river and _lesson(game,"river"):
		was_on_river=true
		return
	was_on_river=is_near_river
	if game.route_length>0 and game.route_length<100 and not game.is_home_goal:
		say("arrive",1,30)
		return
	if game.run.growth.is_skipped or time<next_chat:
		return
	if here.distance_to(C.zone(last_zone))<550 and last_zone not in last_seen:
		last_seen[last_zone]=true
		if (game.run.story==Stories.TRAIN or last_zone not in [4,5,7,9,11]) and last_zone>0 and last_zone not in game.run.lights and not (last_zone in [9,11] and is_fair):
			say("zone"+str(last_zone))
			next_chat=time+16
			return
	var heading := here.direction_to(game.next_point)
	if heading.dot(last_direction)<0.1 and not last_direction.is_zero_approx() and game.route_length>500:
		say("turn",0,40)
		next_chat=time+17
	last_direction=heading

func follow(game: Game,dt: float) -> void:
	var f := game.fight
	if f.hero.is_walking:
		travel_time+=dt
	_progress(game)
	if practice>0 and not f.enemies.any(func(z):return z.hp>0 and z.is_awake and z.windup>0 and z.aim.distance_to(f.hero.pos)<140):
		practice=0
		if current=="roll":
			stop()
	if _warn(game):
		return
	if current=="outside" and (not f.guard.active() or f.guard.outside==0):
		stop()
	if current=="tower" and game.nearby_tower(670)<0:
		stop()
	if current=="cast" and not f.is_aiming:
		stop()
	if current=="move" and travel_time>0.3 or current=="attack" and f.hero.attack>0 or current=="aim" and f.is_aiming:
		stop()
	if current=="market" and (game.encountered.has(0) or is_key) or current=="pot" and (has_key_drop or is_key):
		stop()
	if current=="map" and (game.is_marked or lights>0) or current=="switch" and is_in_wave:
		stop()
	if current in ["house","switch","latch","cart","valve","hay","lamp","chest"] and game.interaction().get("action","")!=previous_command:
		stop()
	if current!="" and current in ["bridge","bridge_left","bridge_right","turn"] and (is_in_wave or game.is_blocked):
		stop()
	# 第一次看见发光箱时，宁可先停下闲聊，也要让孩子听到守塔的玩法。
	if priority<=2 and not f.is_aiming and room<0 and not is_in_wave and travel_time>0.1 and "tower" not in game.run.growth.lessons and game.nearby_tower(510)>=0 and _lesson(game,"tower",2):
		return
	if current!="":
		return
	if not waiting.is_empty():
		say(waiting.pop_front(),3)
		return
	if f.is_aiming:
		if not _lesson(game,"cast"):
			_lesson(game,"cancel")
		return
	_interact_hint(game)
	if current!="":
		return
	if f.guard.active():
		return
	if room<0 and not is_in_wave:
		if game.nearby_crate()>=0 and _lesson(game,"crate"):
			return
		if not is_key and time<12 and travel_time<0.2 and _lesson(game,"move"):
			return
		if f.enemies.any(func(z):return z.is_awake and z.pos.distance_to(f.hero.pos)<390):
			if game.run.kills==0 and _lesson(game,"attack"):
				return
			if f.cooldown==0 and _lesson(game,"aim"):
				return
		if game.run.story==Stories.TRAIN and not is_key and not game.encountered.has(0) and _lesson(game,"market"):
			return
		if game.run.is_key and game.run.lights.is_empty() and not game.is_marked and _lesson(game,"map"):
			return
		if travel_time>15 and _lesson(game,"replay"):
			return
		if travel_time>7 and _lesson(game,"run"):
			return
	_navigation(game)

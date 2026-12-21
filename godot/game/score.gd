extends Node

# 整套乐谱共用 96 秒循环。所有分轨同时起拍，之后只改变音量。
const Game := preload("res://game/adventure.gd")
const TRACKS := ["valley","stream","flute","bells","pizz","fair","room","chase","train","finale"]
const POWER := {4:"flute",5:"bells",7:"pizz"}
var tracks := {}
var levels := {}
var output := {}
var duck := 1.0
var encounter := 0.0
var is_testing := false
var is_focused := true

func _ready() -> void:
	for id in TRACKS:
		levels[id]=0.0
		output[id]=0.0
		if is_testing:
			continue
		var player := AudioStreamPlayer.new()
		var music: AudioStreamOggVorbis = load("res://sound/score/"+id+".ogg")
		music.loop=true
		player.stream=music
		player.volume_linear=0
		add_child(player)
		tracks[id]=player
	for player in tracks.values():
		player.play()

func _exit_tree() -> void:
	stop()

func stop() -> void:
	for player in tracks.values():
		player.stop()
		player.stream=null

func balance(game: Game, mode: String, dt: float, volume: float, is_speaking: bool, trip=null) -> void:
	duck=move_toward(duck,0.29 if is_speaking else 1.0,dt*(8.0 if is_speaking else 1.15))
	var mix := {"valley":0.36,"stream":0.26}
	if game:
		var f := game.fight
		var is_inside := game.room_id>=0
		var is_fighting := f.guard.active() or game.stage>=0 and not game.is_paused_wave
		if is_fighting or f.enemies.any(func(z): return z.is_awake and z.hp>0 and z.pos.distance_to(f.hero.pos)<345):
			encounter=2.5
		else:
			encounter=maxf(0,encounter-dt)
		if game.run.is_won:
			mix={"valley":0.36,"finale":0.42,"fair":0.17}
		elif mode=="lost":
			mix={"room":0.28,"stream":0.14}
		elif is_inside:
			mix={"room":0.38,"stream":0.08}
		else:
			for station in game.run.lights:
				mix[POWER[station]]=0.20
			if game.run.is_fair:
				mix.fair=0.18
			if game.stage==11 and is_fighting:
				mix={"valley":0.14,"train":0.42,"pizz":0.11}
			elif encounter>0:
				mix.chase=0.35
				mix.valley=0.24
			if mode in ["map","pause","cards","help","options","bag","save_error"]:
				volume*=0.62
	elif trip:
		for station in trip.lights:
			mix[POWER[station]]=0.2
		if trip.phase=="fight":
			mix["train" if trip.plan.is_boss else "chase"]=0.35
			mix.valley=0.22
		elif trip.phase=="won":
			mix.finale=0.42
		elif trip.room:
			mix={"room":0.38,"stream":0.08}
		else:
			volume*=0.65
	# 过场有独立乐谱，关掉关卡里的十条分轨，避免战斗音乐串进片头。
	if not is_focused or mode=="film":
		volume=0.0
	for id in TRACKS:
		var target: float = mix.get(id,0.0)
		levels[id]=move_toward(levels[id],target,dt*0.46)
		var gain: float=levels[id]*volume*duck
		if not is_testing and not is_equal_approx(gain,output[id]):
			output[id]=gain
			tracks[id].volume_linear=gain


extends SceneTree

const Main := preload("res://game/main.gd")
const Journey := preload("res://game/journey.gd")
const Guide := preload("res://game/guide.gd")
const Lines := preload("res://game/lines.gd")
const Score := preload("res://game/score.gd")
const DT := 1.0/60
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr(label)

func voices(guide: Guide) -> void:
	check(Lines.TEXT.size()==119,"台词与配音清单")
	for id in Lines.TEXT:
		guide.stop()
		check(guide.say(id) and guide.current==id and guide.player.playing and guide.player.stream.resource_path.ends_with(id+".mp3"),"触发字幕和音频 "+id)
		await process_frame
		var clip := guide.player.stream as AudioStreamMP3
		if clip:
			check(not clip.loop and clip.get_length()>0.5 and clip.get_length()<9 and guide.remaining>=clip.get_length(),"语音不循环且字幕时长足够 "+id)
		else:
			check(false,"缺少 MP3 "+id)
	guide.stop()
	guide.voice_folder="res://tests/missing_guide_audio"
	check(guide.say("key") and guide.current=="key" and not guide.player.playing,"断音时保留完整字幕")
	guide.voice_folder="res://sound/guide"
	guide.tick(12)
	check(guide.current=="" and not guide.player.playing,"过期字幕消失")
	guide.say("turn",1)
	check(guide.say("rush",6,3) and guide.current=="rush" and guide.player.playing,"危险打断指路")
	check(not guide.say("market",1) and not guide.say("rush",6,3),"同一危险去重，低优先级不能打断")
	guide.tick(5)
	check(guide.current=="" and guide.waiting.is_empty(),"旧提示不补播")
	guide.repeat()
	check(guide.current=="rush" and guide.player.playing,"主动重听可播放")
	guide.menu("move")
	check(guide.key(false)=="方向键 / WASD" and guide.key(true)=="左摇杆","字幕按键随输入切换")

func balance(music: Score, game, mode := "play", is_voice := false, amount := 1.0) -> void:
	music.balance(game,mode,2.2,amount,is_voice)

func opening(app: Main) -> void:
	app.begin(Journey.new())
	app.game.ambush_delay=12
	for i in 220:
		app._physics_process(DT)
	check(app.guide.current=="welcome" and app.guide.practice==0,"站在原地也能听完第一句欢迎")
	for i in 79:
		app._physics_process(DT)
	check(app.guide.current=="move","精灵先教移动")
	for i in 140:
		app._physics_process(DT)
	check(app.guide.current=="roll" and app.guide.practice>0,"再教闪避，红区里提供练习时间")

func wave_voice(app: Main) -> void:
	app.begin(Journey.new())
	var game := app.game
	var guide := app.guide
	game.fight.enemies.clear()
	game.stage=4
	guide.follow(game,0)
	check(guide.current=="started","开启电站第一波")
	guide.tick(6)
	game.rest=2.7
	guide.follow(game,0)
	check(guide.current=="rest","第一波结束提示")
	guide.tick(game.rest)
	game.wave=1
	game.rest=0.0
	guide.follow(game,0)
	check(guide.current=="rest","已说到第二波，等精灵讲完，不插入重复提醒")
	guide.tick(6)
	guide.follow(game,0)
	check(guide.current!="again","战斗中不补播过期提醒")
	guide.wave=0
	guide.follow(game,0)
	check(guide.current=="again","没有上一段提醒时仍然播报第二波")

func orchestra(app: Main) -> void:
	var music := app.music
	check(music.tracks.size()==10,"十条同步分轨")
	for key in music.tracks:
		var stream := music.tracks[key].stream as AudioStreamOggVorbis
		check(stream.loop and absf(stream.get_length()-96.0)<0.1 and music.tracks[key].playing,"乐句循环 "+key)
	var orders := [[4,5,7],[5,7,4],[7,4,5],[5,4,7],[4,7,5],[7,5,4]]
	for order in orders:
		var run := Journey.new()
		run.is_key=true
		run.last=0
		app.begin(run)
		var game := app.game
		game.fight.enemies.clear()
		for id in order:
			run.light(id)
			run.last=id
			balance(music,game)
			for station in order:
				check((music.levels[Score.POWER[station]]>0)==(station in run.lights),"供电顺序 "+str(order)+" "+str(id)+" "+str(station))
		check(music.levels.fair==0,"三站亮后还需总开关")
		run.is_fair=true
		balance(music,game)
		check(music.levels.fair>0 and music.levels.valley>0,"乐园合奏")
		game.room_id=0
		var before: float=music.levels.valley
		music.balance(game,"play",DT,1,false)
		check(music.levels.valley<before and music.levels.valley>0 and music.levels.room>0,"室内淡入淡出")
		balance(music,game)
		check(music.levels.room>0 and music.levels.valley==0 and music.levels.pizz==0,"室内独立乐句")
		game.room_id=-1
		game.stage=5
		balance(music,game)
		check(music.levels.chase>0 and music.levels.room==0,"战斗声部")
		game.stage=11
		balance(music,game)
		check(music.levels.train>0 and music.levels.chase==0,"首领战加速声部")
		var original: float = music.tracks.train.volume_linear
		balance(music,game,"play",true)
		check(music.tracks.train.volume_linear<original*0.32,"说话时音乐降低")
		balance(music,game)
		check(is_equal_approx(music.tracks.train.volume_linear,original),"说完后音乐恢复")
		balance(music,game,"play",false,0)
		check(music.tracks.train.volume_linear<0.001,"音乐单独静音")
		game.stage=-1
		run.is_won=true
		balance(music,game,"win")
		check(music.levels.finale>0 and music.levels.train==0,"结局主题")
		balance(music,game,"win")
		check(music.get_child_count()==10,"切换场景不重复创建播放器")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var temp := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_music")
	var base := temp.get_path_absolute()
	var app := Main.new()
	app.save_path=base+".json"
	app.options_path=base+".options"
	app.best_path=base+".best"
	root.add_child(app)
	app.set_physics_process(false)
	await voices(app.guide)
	opening(app)
	wave_voice(app)
	orchestra(app)
	app.hud.is_muted=true
	app._volume()
	app.guide.menu("roll")
	check(not app.guide.player.playing and app.guide.current=="roll","静音保留字幕")
	app.hud.is_muted=false
	app.hud.volumes.voice=0
	app._volume()
	app.guide.menu("roll")
	check(not app.guide.player.playing and app.guide.current=="roll","关闭人声保留字幕")
	app.hud.volumes.voice=80
	app._volume()
	app.guide.repeat()
	check(app.guide.player.playing,"恢复人声可立即重听")
	for path in [app.save_path,app.best_path,app.options_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	app.guide.stop()
	app.queue_free()
	await create_timer(0.45).timeout
	print("Narration: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

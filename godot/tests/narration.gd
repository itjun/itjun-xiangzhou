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
	check(Lines.TEXT.size()==165,"台词与配音清单")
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
	print("MiniMax MP3 ",Lines.TEXT.size())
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

func story_voice(app: Main) -> void:
	for story in 4:
		var run := Journey.new()
		run.story=story
		app.begin(run)
		var g := app.guide
		var game := app.game
		check(g.current=="step%d0"%story,"每条新故事有开场白")
		g.stop()
		g.time=31
		# 起点可能已看得见塔。开场先站定，走到塔旁才计入首次发现。
		g.travel_time=0
		game.fight.enemies.clear()
		g.follow(game,DT)
		check(g.current!="market","新故事不引导拿金钥匙")
		g.stop()
		g.map_opened(game)
		check(g.current=="tower_map","第一次看地图介绍三种塔")
		g.stop()
		g.map_opened(game)
		check(g.current=="","重复开地图不打断选点")
		check("tower" not in run.growth.lessons,"开场站定时不提前消耗守塔教学")
		game.fight.hero.pos=game.plan.towers[0]
		g.travel_time=10
		g.stop()
		g.follow(game,DT)
		check(g.current=="tower","第一次发现守护塔")
		game.fight.guard.begin(game,0)
		g.follow(game,DT)
		check(g.current=="life","生存塔倒计时")
		g.tick(8)
		game.fight.guard.left=14.0
		g.follow(game,DT)
		check(g.current=="ring_progress","精灵解释进度圈")
		game.fight.guard.outside=1.0
		g.follow(game,DT)
		check(g.current=="outside","离圈警告")
		game.fight.guard.outside=0
		g.follow(game,DT)
		check(g.current!="outside","回圈停止警告")
		game.fight.guard.hp=0
		game.fight.guard.tick(game,DT)
		g.follow(game,DT)
		check(g.current=="fallen","失败鼓励")
		game._advance_task()
		g.follow(game,DT)
		check(g.current=="step%d1"%story,"推进故事并换台词")
		check(Lines.speaker("skill"+str(story))==story and Lines.speaker("choose"+str(story))==story,"角色声线索引")
	check(Lines.speaker("keeper")==-2 and Lines.speaker("tower")==-1,"爷爷和精灵分开说话")

func film_audio(app: Main) -> void:
	for i in app.film.CLIPS.size():
		var info: Dictionary=app.film.CLIPS[i]
		var path := app.film.path_for(i)
		var theme := load(path.get_basename()+".ogg") as AudioStreamOggVorbis
		check(ResourceLoader.exists(path) and theme and not theme.loop and absf(theme.get_length()-info.seconds)<0.05,info.name+" 片长和配乐一致")
		var end := 0.0
		for k in info.lines.size():
			var start: float=info.lines[k][0]
			var id: String=info.lines[k][1]
			var who: int=[2,0,0,3,1][i] if k==1 else (-1 if i==4 else -2)
			var line := load("res://sound/guide/"+id+".mp3") as AudioStreamMP3
			check(Lines.speaker(id)==who and not Lines.TEXT[id].is_empty(),info.name+" 对白声线和角色相符")
			check(line and start>=end and start+line.get_length()<info.seconds,info.name+" 对白完整、不重叠")
			if line:
				end=start+line.get_length()
		check(info.lines.size()==2,info.name+" 结局有两句对白")
	app.film.start(3,0.0,0.57)
	check(app.film.volume<0.001 and app.film.audio_track==1 and app.film.song.playing and is_equal_approx(app.film.song.volume_linear,0.57),"音效关闭时只播独立配乐和语音")
	app.film.close()
	app.film.start(1,0.63,0.0)
	check(is_equal_approx(app.film.volume,0.63) and not app.film.song.playing,"关闭配乐仍能听见钟声")
	app.film.close()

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
		balance(music,game,"film")
		check(music.tracks.values().all(func(t):return t.volume_linear<0.001),"短片和战斗音乐不会叠加")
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
	story_voice(app)
	film_audio(app)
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

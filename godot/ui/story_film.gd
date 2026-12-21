extends VideoStreamPlayer

# 文件第 0 轨是带 MiniMax 对白和配乐的完整混音。游戏只取第 1 轨动作声，
# 配乐和对白跟随影片时钟，三项音量互不影响。
const CLIPS := [
	{"name":"apples","seconds":13,"lines":[[1.25,"ending0"],[6.45,"cheer_apples2"]]},
	{"name":"clock","seconds":14,"lines":[[2.55,"ending1"],[8.45,"cheer_clock0"]]},
	{"name":"bridge","seconds":13,"lines":[[3.20,"ending2"],[7.65,"cheer_bridge0"]]},
	{"name":"park","seconds":14,"lines":[[1.00,"ending3"],[6.58,"cheer_park3"]]},
	{"name":"train","seconds":13,"lines":[[0.92,"win"],[6.30,"cheer_train1"]]}
]
const Catalog := preload("res://game/catalog.gd")
signal dialogue(id: String)
signal ended

var song := AudioStreamPlayer.new()
var song_gain := 0.0
var duck := 1.0
var story := -1
var next_line := 0
var last_position := 0.0
var stalled := 0.0

func _ready() -> void:
	add_child(song)
	audio_track=1
	expand=true
	size=Catalog.SCREEN
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()
	finished.connect(_end)
	set_process(false)

func path_for(id: int) -> String:
	return "res://films/"+CLIPS[id].name+".ogv"

func start(id: int, fx_level: float, music_level: float) -> void:
	close()
	story=id
	var path := path_for(story)
	if not ResourceLoader.exists(path):
		_failed(path)
		return
	stream=load(path)
	if not stream:
		_failed(path)
		return
	next_line=0
	last_position=0
	stalled=0
	volume=fx_level
	song_gain=music_level
	duck=1.0
	song.stream=load(path.get_basename()+".ogg")
	song.volume_linear=song_gain
	set_hold(false)
	show()
	play()
	if song.stream and song_gain>0:
		song.play()
	set_process(true)

func set_hold(value: bool) -> void:
	paused=value
	song.stream_paused=value

func balance(dt: float, is_speaking: bool) -> void:
	if paused or story<0 or not song.playing:
		return
	duck=move_toward(duck,0.32 if is_speaking else 1.0,dt*(6.0 if is_speaking else 1.23))
	song.volume_linear=song_gain*duck

func close() -> void:
	set_process(false)
	hide()
	song.stop()
	song.stream=null
	stop()
	stream=null
	story=-1

func _process(dt: float) -> void:
	if paused or story<0:
		return
	var elapsed := stream_position
	# 切回窗口或解码曾卡顿时才校正伴奏，正常播放不反复跳转。
	if song.playing and elapsed<CLIPS[story].seconds-0.3 and absf(song.get_playback_position()-elapsed)>0.22:
		song.seek(elapsed)
	if elapsed>last_position:
		last_position=elapsed
		stalled=0.0
	else:
		stalled+=dt
	# 解码失败也能到成绩页，已经保存的通关记录不受影响。
	if stalled>3.0 or elapsed>CLIPS[story].seconds+2.0:
		_failed(path_for(story))
		return
	var lines: Array=CLIPS[story].lines
	if next_line<lines.size() and elapsed>=lines[next_line][0]:
		dialogue.emit(lines[next_line][1])
		next_line+=1

func _failed(path: String) -> void:
	push_error("结局短片无法播放 "+path)
	_end()

func _end() -> void:
	if story>=0:
		close()
		ended.emit()

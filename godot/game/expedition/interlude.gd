extends RefCounted

# 这里的时间都从本段镜头开始算。剧情只展示已经发生的事，不在镜头里发奖、改任务或模拟战斗。
const ENDINGS := ["cart","signal","ribbon","station","board"]
const SHOTS := {
	"ride":{
		"seconds":2.5,"cut":1.25,
		"lines":["三站都亮啦！站长来接我们了。","到乐园啦！一起去合总闸吧。"],
		"sounds":[[0.12,"tower-chime"],[2.15,"flower"]]
	},
	"cart":{
		"seconds":6.8,"cut":3.4,
		"lines":["爷爷把最后一筐苹果送到了。","叮！车底掉下了什么？是钟楼的齿轮！"],
		"voices":["ending0","step10"],"sounds":[[2.6,"flower"],[3.3,"tower-chime"]]
	},
	"signal":{
		"seconds":6.8,"cut":3.3,
		"lines":["咚、叮、咚！钟声又传到了河对岸。","守桥人在摇旗。奶奶和弟弟还没过桥！"],
		"voices":["cheer_clock0","story2"],"sounds":[[0.2,"tower-chime"],[0.96,"flower"],[1.72,"tower-chime"]]
	},
	"ribbon":{
		"seconds":6.5,"cut":3.1,
		"lines":["我们一起过了桥，一个也没落下。","弟弟捡到一块旧彩旗。能用它做星灯吗？"],
		"voices":["","story3"],"sounds":[[2.8,"flower"]]
	},
	"station":{
		"seconds":6.9,"cut":3.4,
		"lines":["你做的三盏灯，照亮了回家的路。","站长带着钥匙来了。末班车还在等电！"],
		"voices":["fair","story4"],"sounds":[[3.5,"tower-chime"]]
	},
	"board":{
		"seconds":5.6,"cut":2.8,
		"lines":["最后一家人也到了！","坐在奶奶身边，一起回家吃团圆饭。"],
		"sounds":[[0.4,"tower-chime"],[3.85,"checkpoint"]]
	},
	"repair":{
		"seconds":3.3,"lines":["滴答，滴答……怎么多了一声鼓响？"],
		"sounds":[[0.36,"flower"],[1.13,"flower"],[1.9,"flower"],[2.28,"block"]]
	},
	"rails":{
		"seconds":3.0,"lines":["长板、短板都钉稳了。牵好手，慢慢走。"],
		"sounds":[[0.55,"block"],[0.97,"block"],[1.44,"flower"]]
	},
	"stream":{
		"seconds":4.0,"lines":["袋子捞走了。小鱼游过去，水车也转起来了！"],
		"voices":["water"],"sounds":[[0.83,"flower"]]
	},
	"fair":{
		"seconds":5.6,"cut":3.0,
		"lines":["收到星灯旗！师傅接通了电源。","摩天轮亮了！咦，谁在捣乱？"],
		"sounds":[[0.8,"block"],[1.22,"tower-chime"],[2.51,"flower"]]
	},
	"relay":{
		"seconds":3.9,"lines":["三站的电送到了！到桥头举旗，接乡亲们回家。"],
		"sounds":[[0.4,"flower"],[0.91,"flower"],[1.42,"flower"],[2.1,"tower-chime"]]
	},
	"queue":{
		"seconds":3.6,"lines":["谢谢你让路，奶奶和弟弟先检票。"],
		"sounds":[[1.23,"block"],[1.86,"block"]]
	},
	"stamp":{
		"seconds":2.7,"lines":["咔哒，盖好啦！你的座位就在奶奶旁边。"],
		"sounds":[[0.83,"block"],[1.16,"flower"]]
	}
}

var id: String
var age: float
var shot: Dictionary

func _init(name: String, time := 0.0) -> void:
	id=name
	age=time
	shot=SHOTS[id]

func beat() -> int:
	return int(age>=shot.get("cut",INF))

func line() -> String:
	return shot.lines[beat()]

func voice() -> String:
	return shot.voices[beat()] if shot.has("voices") else ""

func progress(from: float, until: float) -> float:
	return smoothstep(from,until,age)

func advance(dt: float) -> String:
	var before := age
	age+=dt
	for cue in shot.sounds:
		if before<cue[0] and age>=cue[0]:
			return cue[1]
	return ""

# 读档只能接着看当前任务的镜头，不能借一个旧镜头跳到下一章。
static func expected(run) -> String:
	if not run.tale:
		return ""
	if run.phase=="arrival" and run.tale.is_series:
		return ENDINGS[run.story]
	if run.phase=="inside" and run.room_id==run.plan.room:
		if run.room_id==6 and run.flags.get("pendulum",false):
			return "repair"
		if run.room_id==17:
			if run.flags.get("ticket",false):
				return "stamp"
			if run.tale.step==2:
				return "queue"
	if run.phase=="walk" and not run.history.is_empty():
		return {"rail":"rails","wheel":"stream","park":"fair","power":"relay"}.get(run.history[-1].site.action,"")
	return ""

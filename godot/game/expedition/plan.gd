extends RefCounted

# 种子只描述当局。地形、敌群、掉落和抽卡各取独立序列，战斗帧率不参与生成。
const C := preload("res://game/catalog.gd")
const Stories := preload("res://game/stories.gd")
const VERSION := 31
const LENGTH := [5,5,6,6,8]
const LAST_DRAFT := [3,3,4,4,5]
const RISKS := [[2,4],[2,4],[2,4,5],[2,4,5],[2,4,6]]
const BOSS_HP := [3600,3800,3950,4100,4700]
const FAMILY_HP := [2700,2800,2950,3050,3600]
const COOLDOWNS := [9.0,8.0,8.5,8.5]
const INTRO := [
	"果农的苹果筐翻了。捡齐两筐，咱们一起推车去庄园。",
	"果农在车底发现了一枚齿轮。赶紧把它送回钟楼！",
	"钟声响了，对岸还有人没回来。带上木板，去接乡亲们。",
	"过桥的电工带来了保险丝。咱们分头接电，点亮摩天轮。",
	"乐园亮了，站台还黑着。拿到钥匙，接通三站，赶上末班车。"
]
const BEFORE := [
	"它追的是苹果！把空筐推到墙边，引它撞墙。",
	"听，钟声里多了一拍。躲过前两下，引第三下敲响金钟。",
	"最后一家还在桥上！绕到盾牌背后，等它冲过头。",
	"哪盏灯在倒着转？找到真身，打中两次就能赶走影子。",
	"它先跺脚再冲刺，半血后还会回头。趁它喘气时出手！"
]
const TASKS := [
	["捡第一筐苹果","装好第二筐","在酿果坊接车","护送苹果车","保住庄园的苹果"],
	["拾起小齿轮","找回钟摆","带上发条","试敲大钟","让钟声传遍山谷"],
	["取修桥木板","接应乡亲","护送到东岸","修好桥栏","守住桥面","挡住桥头队长"],
	["拿到保险丝","接通第一路电","接通水车电源","修好摩天轮","合上总闸","赶走捣蛋鬼"],
	["夺回金钥匙","第一座电站","第二座电站","第三座电站","切换乐园电源","穿过站前街","到大厅核票","赶上末班车"]
]
# 清场后只需走到近处的剧情物。室内办过、护送完成的目标不重复拾取。
const OBJECTIVES := [
	{1:"收第一筐",2:"装第二筐",3:"接果车"},
	{1:"捡齿轮",3:"装发条",4:"试敲大钟"},
	{4:"修好桥栏"},
	{1:"拿保险丝",2:"接通电源",3:"开水闸",4:"修摩天轮",5:"合总闸"},
	{1:"捡金钥匙",2:"点亮电站",3:"点亮电站",4:"点亮电站",5:"送电到车站"}
]
const ZONES := [
	[[1],[1,0],[1],[2,10],[2]],
	[[1,0],[3],[4,6],[5],[5]],
	[[7],[8],[8,0],[8],[8],[8]],
	[[0,3],[4,5],[7],[9],[9],[9]],
	[[0],[],[],[],[9],[10,0],[11],[11]]
]
const MAIN_ROOMS := [
	{3:1,5:2},{2:6},{1:12,2:7},{3:11},{7:17}
]
# 一间支屋就是一个低风险出口，不重复领取同时出现的战斗奖励。
const SIDE_ROOMS := [
	{4:0},{2:3,3:15,4:8},{3:10,5:8},{3:9,4:13,5:15},{6:14}
]
const BRIDGES := ["北石桥","北木桥","木桥","南石桥"]
const TOWER_NAMES := ["生存塔","攻击塔","征服塔"]
const ELITES := ["铁锅怪","木门怪","吹哨怪"]
const MONSTERS := {
	"walker":{"cost":1,"hp":375,"speed":83,"height":83},
	"runner":{"cost":2,"hp":250,"speed":154,"height":79},
	"orange":{"cost":3,"hp":200,"speed":88,"height":84}
}

var story: int
var stage: int
var seed_value: int
var zone: int
var route: String
var bridge: int
var tower: int
var elite: int
var room := -1
var side := -1
var is_boss := false
var is_station := false
var is_tower := false
var is_elite := false
var is_indoor_only := false
var budget: int
var wave_count: int
var hp_scale: float
var formation := ""
var patrol := []
var damage: int
var single: int
var tag: String
var town: Stories.Town
var center := Vector2.ZERO
var is_family := false
var is_crossing := false
var activity := ""
var story_task := ""

# 街区决定碰撞和机关，难度只看当前进度。电站顺序不改变同一段的预算。
func locate(map: Stories.Town, site: Dictionary, family: bool) -> void:
	town=map
	center=site.at
	activity=site.get("action","")
	story_task=site.get("task","")
	zone=site.zone
	room=site.room
	is_family=family
	is_indoor_only=room>=0
	if activity!="" and story==Stories.TRAIN and stage==1:
		is_elite=false
	is_crossing=site.get("bridge",-1)>=0
	if is_crossing:
		bridge=site.bridge
	if zone==7:
		elite=1
	elif elite==1:
		elite=0
	if is_station and zone==5:
		elite=2
	# 第一场先学走位。后段靠组合和机关加压，留下送车、修桥的时间。
	var late := stage>=4
	wave_count=2 if stage==1 or is_tower else 3
	hp_scale=(0.57 if stage==1 else (0.74 if late else 0.65))*(0.90 if family else 1.0)
	damage=([4,5,6] if family else [6,7,8])[0 if stage==1 else (2 if late else 1)]
	if family and story>=2 and activity in ["fight","boss"]:
		damage=4
	if activity!="":
		hp_scale=[0.65,0.85,1.10,1.35,1.60][story]*(0.9 if family else 1.0)
	tag+="town/%d/%d/"%[zone,int(is_family)]

func leader_health() -> int:
	if activity!="":
		return ([2600,3800,5400,7400,10000] if is_family else [3500,5200,7400,10000,13500])[story]
	return FAMILY_HP[story] if is_family else BOSS_HP[story]

func hold_time() -> float:
	return 25.0 if not town else (12.0 if is_family else 16.0)

static func bridge_for(number: int, id: int) -> int:
	return ("%d/bridge/%d"%[number,id]).hash()%C.BRIDGES.size()

func _init(id: int, level: int, number: int, station := -1, choice := "road") -> void:
	story=id
	stage=level
	seed_value=number
	route=choice
	tag="%d/%d/%d/%d/%d/"%[VERSION,number,id,level,station]
	is_boss=level==LENGTH[id]
	is_station=id==Stories.TRAIN and level in [2,3,4]
	var pool: Array=ZONES[id][level-1]
	zone=station if is_station else pool[rng("area").randi_range(0,pool.size()-1)]
	# 第一个分岔决定方向，之后同一座桥两岸衔接。
	bridge=bridge_for(number,id)
	room=MAIN_ROOMS[id].get(level,-1)
	if is_station:
		room={4:5,5:6,7:11}[zone]
	side=SIDE_ROOMS[id].get(level,-1)
	if id==Stories.TRAIN and level==6 and rng("ticket").randi()%2:
		side=16
	is_indoor_only=choice=="house" or (id==Stories.TRAIN and level==7)
	tower=rng("tower").randi_range(0,2)
	elite=1 if zone==7 else rng("elite").randi_range(0,2)
	is_tower=choice=="tower"
	is_elite=choice=="elite" or (id==Stories.TRAIN and level==1)
	if id==Stories.TRAIN and level==1:
		elite=0
	if (is_station or id==Stories.PARK) and zone in [4,5]:
		elite=0 if zone==4 else 2
	# 试钟和乐园总闸不能再装水闸。木门怪只在能开闸破盾的场地出场。
	if elite==1 and ((story==Stories.CLOCK and stage==4) or (story==Stories.PARK and zone==9)):
		elite=2
	if is_boss:
		route="boss"
	tag+=route+"/"
	if stage==1:
		_stage_stats(4,8,1.0,8,100)
	elif stage<=3:
		_stage_stats(5,7,1.08,9,120)
	elif LENGTH[id]==5:
		_stage_stats(5,8,1.12,10,150)
	elif LENGTH[id]==6:
		_stage_stats(5,8,1.16,11,160)
	else:
		_stage_stats(6,7,1.20,12,170)

func _stage_stats(waves: int, points: int, scale: float, power: int, dps: int) -> void:
	wave_count=waves
	budget=points
	hp_scale=scale
	damage=power
	single=dps

func rng(channel: String) -> RandomNumberGenerator:
	var stream := RandomNumberGenerator.new()
	stream.seed=(tag+channel).hash()
	return stream

func task() -> String:
	if not story_task.is_empty():
		return story_task
	if is_station:
		return "点亮"+str(C.ZONES[zone][0])
	return TASKS[story][stage-1]

func has_power_box() -> bool:
	if activity=="challenge":
		return false
	return is_station or (story==Stories.PARK and stage in [2,3,5]) or (story==Stories.TRAIN and stage==5)

func objective() -> String:
	if activity=="challenge" or activity=="fight" and story==Stories.PARK:
		return ""
	if activity=="fight":
		return {Stories.APPLES:"收好果筐",Stories.CLOCK:"取回发条"}.get(story,"")
	if town and story==Stories.CLOCK and stage==2:
		return "取钟摆"
	return "" if is_indoor_only else OBJECTIVES[story].get(stage,"")

func title() -> String:
	if is_boss:
		return Stories.BOSSES[story]
	if is_indoor_only:
		return C.HOUSES[side if route=="house" else room][0]
	return C.ZONES[zone][0]

func branches(extras: int) -> Array:
	if is_boss or is_indoor_only or stage==1:
		return []
	var offers := []
	if stage in RISKS[story] and extras<2:
		offers.append("tower" if rng("risk").randi()%2==0 else "elite")
	if side>=0 and (offers.is_empty() or rng("rest").randi()%2==0):
		offers.append("house")
	if offers.is_empty():
		return []
	if offers.size()<2:
		offers.append("road")
	return offers

func has_draft() -> bool:
	return stage<=LAST_DRAFT[story]

func wave(index: int) -> Array:
	if not patrol.is_empty():
		return patrol
	if is_boss:
		return ["boss"]
	if is_elite:
		return ["elite","walker","runner"] if index==0 else ["walker","runner"]
	if town:
		if is_tower and index>=2:
			return ["runner","walker"] if index==4 else ["runner","runner","walker","walker"]
		var pack := ["walker","walker","walker"]
		if index==0 and stage==1:
			pack.append("runner")
		elif rng("variant/%d"%index).randi()%2:
			pack.append("orange")
		else:
			pack.append_array(["runner","runner"])
		if stage>=4:
			pack.append("walker")
		return shuffled(pack,rng("wave/%d"%index))
	if is_tower and index>=2:
		if index==4:
			return ["walker","runner","runner"]
		return ["runner","runner","walker","walker","walker","runner","walker"]
	var points := 7 if is_tower else budget
	var stream := rng("wave/%d"%index)
	var kinds: Array=["walker","orange"] if stream.randi()%2 else ["runner","runner"]
	for i in points-4:
		kinds.append("walker")
	return shuffled(kinds,stream)

static func shuffled(source: Array, stream: RandomNumberGenerator) -> Array:
	var out := source.duplicate()
	for i in range(out.size()-1,0,-1):
		var j := stream.randi_range(0,i)
		var item = out[i]
		out[i]=out[j]
		out[j]=item
	return out

func has_chest() -> bool:
	if is_boss or is_indoor_only:
		return false
	if is_elite:
		return story==Stories.TRAIN and stage==1
	return is_tower or stage%2==1 or rng("box").randi()%2==0

func is_escort() -> bool:
	return (story==Stories.APPLES and stage==4) or (story==Stories.BRIDGE and stage==3)

func mechanism() -> String:
	if is_boss:
		return ["空筐","金钟","桥栏","彩灯",""][story]
	if activity in ["challenge","fight"] and zone==9 and story==Stories.PARK:
		return "护灯铃"
	if story==Stories.CLOCK and stage==4:
		return "金钟"
	if story==Stories.TRAIN and stage==5:
		return "电箱"
	if is_station or story==Stories.PARK:
		return {4:"草捆",5:"金钟",7:"水闸",9:"电箱"}.get(zone,"")
	if is_elite and elite==1:
		return "水闸"
	return ""


func is_definite_end(count: int) -> bool:
	if is_tower:
		return false
	if is_boss:
		return count>=1
	return count>=(2 if is_elite else wave_count)


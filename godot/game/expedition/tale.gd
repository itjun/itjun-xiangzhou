extends RefCounted

const Road := preload("res://game/expedition/itinerary.gd")
const Plan := Road.Plan
const C := Plan.C
const Kit := preload("res://game/expedition/loadout.gd")

# 每一章既能单独重玩，也能作为同一个傍晚的一部分。
const TITLE := "雨后的星灯节"
const OPENING := "雨停了！一家人约好，帮完乡亲就坐末班车回家吃团圆饭。"
const TITLES := ["爷爷的苹果筐","找回钟声","牵手过右江","河边的星灯","一起坐车回家"]
const GOALS := [
	"打扫果园，洗净双手分苹果",
	"拼好零件，让钟声传到桥头",
	"修好桥栏，陪奶奶和弟弟过桥",
	"清理河岸，和家人做一串彩灯",
	"分头给三站送电，接大家回家"
]

# 地区、地图横纵坐标、玩法、任务、到达前的对白、完成后的交接。
const CHAPTERS := [
	[
		[1,107,804,"fight","护住爷爷的果筐","爷爷的筐翻啦！赶走泥团怪，帮他捡苹果。","爷爷收好了苹果。风把包装纸吹到草丛里了！"],
		[1,139,755,"paper","清扫果园小路","和家人走到一堆废纸旁，捡进回收筐。","果树下干净了！去酿果坊借车，给邻居送苹果。"],
		[1,176,691,"house","去酿果坊借车","进屋取把手，挑条小巷推车去庄园。","扶好车把！庄园的爷爷奶奶还等着尝苹果呢。"],
		[2,228,588,"wash","洗净双手分苹果","跟着果车去水池。刚打扫完，先洗手再分苹果。","洗净的苹果分好啦！贪吃怪正朝最后一筐跑来。"],
		[2,246,479,"boss","护住分享的苹果","贪吃怪要抢苹果，快把它引向空筐！","大家都有苹果了。咦，车底怎么有钟楼的齿轮？"]
	],
	[
		[2,277,456,"gear","找齐小齿轮","一路有齿轮的印子！沿着印子把零件捡回来。","齿轮有了！西门岗亭的老伯听见钟摆落在石阶上。"],
		[3,221,311,"chime","听钟声找钟摆","试一试老伯的小钟，敲出同样的节拍。","钟摆跟着响了！最后一根发条在风车旁。"],
		[4,448,183,"fight","从泥怪手里取回发条","发条缠在泥怪脚上，去风车旁把它取回来。","零件齐了！钟表师傅在高台下的铺子里等我们。"],
		[5,652,106,"house","和师傅一起修钟","师傅扶着大钟，进钟表铺装上找回来的三个零件。","大钟走起来了，可怎么总多出一拍？"],
		[5,762,136,"boss","让钟声传过右江","鼓手在捣乱！第三拍把它引到金钟旁。","钟响了！守桥人摇起小旗，奶奶和弟弟还没过河。"]
	],
	[
		[5,797,150,"wood","和家人搬桥板","钟楼师傅备好了木板。大家一人搬一块去修桥。","木板齐啦！树荫下有位奶奶带着弟弟在等我们。"],
		[8,937,296,"care","接奶奶和弟弟","奶奶走得慢，弟弟有点怕。我们分分工吧。","一家人排好队，先到西岸把路上的泥怪赶走。"],
		[8,0,0,"fight","护住西岸的祖孙","泥怪围住了桥头！守在祖孙身边，一起赶走它们。","路口清出来了。先修好护栏，再请奶奶上桥。"],
		[8,0,0,"rail","帮守桥人配桥板","两处缺口不一样长。给守桥人递合适的桥板。","护栏牢靠了。跟着脚印稳稳地走，别落下家人。"],
		[8,0,0,"cross","陪祖孙走过桥","小步走，等一等奶奶。到三处脚印接应家人。","奶奶和弟弟到东岸了！还有一家人没过来。"],
		[8,0,0,"boss","挡住桥头队长","等队长冲过头，绕到木盾背后再出手。","最后一家也过来了！弟弟发现河边挂着一串破彩旗。"]
	],
	[
		[8,0,0,"shore","收拾岸上的废彩旗","留在岸上，和家人把散落的彩旗收进袋子。","水边干净了！水车还没动，去看看引水渠。"],
		[7,1294,425,"wheel","帮师傅疏通水渠","水车师傅关好了闸。看看哪样东西堵住了水渠。","水车开工啦！用干净的旧布给乐园做一串星灯吧。"],
		[9,1312,681,"paint","给星灯配颜色","选三块喜欢的布，和家人做成星灯。","灯串挂好了！捣蛋鬼派泥怪去抢孩子们的灯。"],
		[9,1353,704,"fight","保护孩子们的灯串","摇响护灯铃，拦住泥怪，等小朋友走到安全的地方。","小朋友都到齐了。去摩天轮旁给师傅送亮灯信号。"],
		[9,1356,772,"park","给师傅发亮灯信号","等大家坐稳了，举旗请师傅合上乐园总闸。","摩天轮转起来了！怎么有一盏灯在倒着转？"],
		[9,1360,767,"boss","找到捣蛋鬼","看哪一盏灯倒着转，找出捣蛋鬼的真身。","灯都亮了！站长送来钥匙，请大家帮末班车送电。"]
	],
	[
		[9,1338,796,"key","接过站长的钥匙","团圆饭快开了！接过钥匙，去三座电站找家人。","家人已分头赶去三站。带上钥匙，先找谁？"],
		[9,0,0,"station","和家人点亮第一站","亲自到电站扳动电箱，按自己的顺序送电。","第一盏站灯亮了！看看还有谁在等信号。"],
		[9,0,0,"station","和家人点亮第二站","找亮着小旗的电站，帮下一位家人送电。","两站有电了！再接通最后一站。"],
		[9,0,0,"station","和家人点亮第三站","去最后一座电站，和家人配合。","三站都亮了！去乐园总闸旁通知电工。"],
		[9,1356,772,"power","把电送到车站","回到摩天轮下，告诉电工有几站准备好了。","车灯亮了！到桥头给邻居们引路。"],
		[10,618,753,"fight","清出通往车站的小路","赶走挡路的泥怪，给老人和孩子留出一条路。","邻居们跟上了！到候车大厅，请老人和孩子先检票。"],
		[11,690,895,"house","陪祖孙到大厅检票","先扶奶奶和弟弟进大厅，再请站长给车票盖章。","车票盖好章了！站台上怎么传来咚咚的脚步声？"],
		[11,712,894,"boss","守住末班车站台","大家都在车上等你。躲开大脚印，赶走最后的泥怪！","车开啦！留个座给奶奶，全家一起回家吃团圆饭。"]
	]
]
const TRAILS := {
	"rally":["桥头等车的乡亲"],
	"wash":["给奶奶分苹果","给弟弟分苹果"],
	"paper":["散落的包装纸"],
	"gear":["一包小齿轮"],
	"wood":["一捆桥板"],
	"cross":["等奶奶上桥","在桥中间会合","陪弟弟到东岸"],
	"shore":["河岸的彩旗"],
	"station":["扳动电箱"],
	"key":["站长的金钥匙"]
}
const ACTIONS := {
	"rally":"举旗招呼乡亲",
	"paper":"把废纸放进筐", "gear":"捡起齿轮", "wood":"搬起桥板",
	"shore":"收起旧布", "key":"接过钥匙", "station":"扳动电箱"
}
# 相邻章节在交接处重叠，守桥章节含四座完整的桥。单位与镇图一致。
const DISTRICTS := [
	Rect2(0,340,390,684),Rect2(0,0,897,1024),Rect2(0,0,1536,1024),
	Rect2(0,0,1536,1024),Rect2(0,0,1536,1024)
]
const EDGES := ["north","south","west","east","station","park"]

static func locked(story: int) -> Dictionary:
	var gates := {}
	if story in [1,2,3]:
		gates.station=Rect2(C.world(398,615),C.world(486,409))
	if story==2:
		gates.park=Rect2(C.world(1245,650),C.world(291,374))
	return gates

static func accessible(story: int, p: Vector2) -> bool:
	if not region(story).has_point(p):
		return false
	for gate in locked(story).values():
		if gate.has_point(p):
			return false
	return true
const GIFTS := [["布腰带"],["铜齿轮"],["小发条"]]
const EARLY_VISITS := {
	1:[0,3,"借车告示","小推车借给来送苹果的人。先帮爷爷把果园收拾好吧。"],
	6:[1,4,"修钟图纸","钟表师傅还缺齿轮、钟摆和发条。找齐再和他一起修钟。"],
	17:[4,7,"时刻表","末班车在日落时开。送好电，再来核票吧。"]
}

static func region(story: int) -> Rect2:
	var rect: Rect2=DISTRICTS[story]
	return Rect2(rect.position*C.SCALE,rect.size*C.SCALE)

static func bounds_for(town: Road.Town, rect: Rect2, story := -1) -> void:
	var edges := {
		"north":Rect2(0,rect.position.y-84,C.SIZE.x,84),
		"south":Rect2(0,rect.end.y,C.SIZE.x,84),
		"west":Rect2(rect.position.x-84,0,84,C.SIZE.y),
		"east":Rect2(rect.end.x,0,84,C.SIZE.y)
	}
	edges.merge(locked(story))
	for key in EDGES:
		var strip: Rect2=edges.get(key,Rect2())
		if town.gates.has(key) and strip!=town.gates[key]:
			town.set_gate(key,town.gates[key],false)
		if town.bounds.intersects(strip):
			town.set_gate(key,strip,true)

# 选择在街上完成，走开再回来能接着做。-1 表示每种做法都有用。
const WORK := {
	"clock":{
		"buttons":["齿轮","钟摆","发条"],
		"lines":["先装一件边上有小齿的零件。","再挂上会左右摇摆的零件。","最后拧紧卷成一圈的零件。"],
		"sequence":[0,1,2],"hints":["找一找，谁的边上有一圈小齿？","把长长的钟摆挂到下边。","发条能让齿轮转起来。"]
	},
	"wash":{
		"buttons":["抹肥皂搓洗","打湿双手","冲净擦干"],
		"lines":["手上沾着泥，先做哪一步？","手心、手背和指缝都搓一搓。","泡泡搓好啦，还有最后一步。"],
		"sequence":[1,0,2],
		"hints":["先用水把双手打湿。","用肥皂搓洗，别漏了指缝。","用清水冲净泡泡，再擦干手。"]
	},
	"chime":{
		"buttons":["敲大钟","敲小钟"],
		"lines":["跟我敲。大、小、大。第一拍用哪口钟？","咚！大、小、大。第二拍呢？","咚、叮！把最后一拍接上。"],
		"sequence":[0,1,0],"hints":["从大钟开始。","中间换小钟。","最后再敲一下大钟。"]
	},
	"care":{
		"buttons":["陪奶奶慢慢走","牵着弟弟的手"],
		"lines":["你想陪谁过桥？我来照顾另一位。"],"sequence":[-1]
	},
	"rail":{
		"buttons":["递两格短板","递三格长板"],
		"lines":["桥上边的绳子挂着几个号牌？递一块一样长的板。","上边补好了！桥下边还差几格？"],
		"sequence":[1,0],"hints":["短板够不到另一头，换一块长的。","还剩两格，短的刚好能放下。"]
	},
	"wheel":{
		"buttons":["水里的小鱼","堵住水口的袋子","岸上的小花"],
		"lines":["师傅在水渠边等着。请他清理哪一样？"],"sequence":[1],
		"hints":["让小鱼游、让小花开。再找找水口的垃圾。"]
	},
	"paint":{
		"buttons":["木棉红","稻穗黄","右江蓝"],
		"lines":["第一盏像什么颜色的星星？","再挑一块布，可以重复喜欢的颜色。","最后一盏！挂好后去看看你的作品。"],
		"sequence":[-1,-1,-1]
	},
	"park":{
		"buttons":["举起星灯旗","举起停车旗"],
		"lines":["大家都坐稳了。师傅说，举起星灯旗就能亮灯。"],"sequence":[0],"hints":["停车旗是请师傅停下来。找找星灯旗吧。"]
	},
	"power":{
		"buttons":["三站都准备好了","还差一站"],
		"lines":["看看亮起的站灯。告诉电工，三站都准备好了吗？"],"sequence":[0],"hints":["数数亮起的灯，一、二、三。"]
	}
}

var is_series := false
var past := []
var step := 0
var companion := -1
var colors := []
var is_playing := false
var points := PackedVector2Array()

func count(action: String) -> int:
	if action=="wash":
		return WORK.wash.sequence.size()+TRAILS.wash.size()
	if action in WORK:
		return WORK[action].sequence.size()
	return maxi(1,points.size())

func trail_step(action: String) -> int:
	return step-WORK.wash.sequence.size() if action=="wash" else step

func _init(series := false) -> void:
	is_series=series

func partner(hero: int, station: int) -> String:
	var offset := C.STATIONS.find(station) if station>=0 else 0
	return C.HEROES[(hero+offset+1)%4].name

# 交接时保存完整背包，纪念品和拿手本领用于回顾。
func remember(kit: Kit, at: Vector2, elapsed: float, kills: int, retries: int) -> void:
	var skill := ""
	for key in kit.ranks:
		if skill=="" or kit.rank(key)>kit.rank(skill):
			skill=key
	for key in Kit.SKILLS[kit.hero_id]:
		if kit.rank(key)>0 and (skill not in Kit.SKILLS[kit.hero_id] or kit.rank(key)>kit.rank(skill)):
			skill=key
	var gift: String=GIFTS[past.size()%GIFTS.size()][0]
	past.append({"build":kit.snapshot(),"at":at,"skill":skill,"rank":kit.rank(skill),"gift":gift,"pocket":kit.pocket,"seconds":elapsed,"kills":kills,"retries":retries})
	if not colors.is_empty():
		past[-1].colors=colors.duplicate()
	if companion>=0:
		past[-1].companion=companion

func _valid_colors(values, length: int) -> bool:
	return values is Array and values.size()==length and values.all(func(value):return value is int and value in [0,1,2])

func valid_history(story: int, stage: int, kit: Kit) -> bool:
	if past.size()!=(story if is_series else 0):
		return false
	if companion not in ([0,1] if story==2 and stage>2 else [-1]):
		return false
	var expected := (3 if stage>3 else step) if story==3 and stage>=3 else 0
	if not _valid_colors(colors,expected):
		return false
	for i in past.size():
		var info=past[i]
		if not info is Dictionary or not info.get("at") is Vector2 or not info.at.is_finite() or not Rect2(Vector2.ZERO,C.SIZE).has_point(info.at):
			return false
		var build=info.get("build")
		if not build is Dictionary or not build.get("weapon") is int or not Kit.new(kit.hero_id,build.weapon%2==1).restore(build):
			return false
		if info.get("skill") not in Kit.SKILLS[kit.hero_id]+Kit.DEFENSE+Kit.OFFENSE or info.get("pocket") not in Kit.SUPPLIES.slice(1)+[""]:
			return false
		var level=info.get("rank",1)
		if not level is int or level<1 or level>(3 if info.skill in Kit.SKILLS[kit.hero_id] else 2):
			return false
		if not info.get("seconds") is float or not is_finite(info.seconds) or info.seconds<0 or not info.get("kills") is int or info.kills<0 or not info.get("retries") is int or info.retries<0:
			return false
		if [info.get("gift")] not in GIFTS:
			return false
		if i==2 and info.get("companion") not in [0,1] or i==3 and not _valid_colors(info.get("colors"),3):
			return false
	return true

func valid_site(site: Dictionary, story: int, stage: int) -> bool:
	if not site.get("at") is Vector2 or not site.at.is_finite() or not region(story).has_point(site.at):
		return false
	var row: Array=CHAPTERS[story][stage-1]
	var is_post: bool=row[3]=="station"
	if not site.get("station") is int or site.station not in (C.STATIONS if is_post else [-1]):
		return false
	if site.get("zone")!=(site.station if is_post else row[0]):
		return false
	if not site.get("task") is String or not site.get("name") is String:
		return false
	return site.get("action")==row[3] and site.get("route")=="road"

func sites(town: Road.Town, story: int, stage: int, number: int, lights: Array, flags: Dictionary, extras: int) -> Array:
	var row: Array=CHAPTERS[story][stage-1]
	var position := row.slice(0,3)
	if row[3]=="house":
		position.append({0:1,1:6,4:17}[story])
	var leg := {"row":position,"is_safe":true}
	if row[3] in ["wheel","park","power"]:
		leg.fixed=true
	var is_rally: bool=story==4 and stage==6 and flags.get("rally",false)
	if is_rally:
		# 乐园回车站要经过南桥，在西岸接到乡亲，再继续同一段路。
		var south: Array=C.BRIDGES[3]
		leg.row=[8,south[0]-south[2]*0.5-14,south[1]]
		leg.fixed=true
	# 钟楼在西岸，乐园在东岸。跟着本局选中的那座桥过江，东岸的彩旗就挂在出口旁。
	if story==2 or story==3 and stage==1:
		var bridge := Plan.bridge_for(number,2)
		var b: Array=C.BRIDGES[bridge]
		var west: float=b[0]-b[2]*0.5
		var east: float=b[0]+b[2]*0.5
		if story==3:
			leg.row=[8,east+61,b[1]+32]
		elif stage==2:
			leg.row=[8,west-76,lerpf(150,b[1],0.66)]
		elif stage>=3:
			leg.bridge=bridge
			leg.row=[8,[west-37,west-6,east+4,east+34][stage-3],b[1]]
	var selection := Road.sites(town,story,stage,number,lights,flags,extras,leg)
	for site in selection:
		site.action=row[3] if site.route=="road" else "challenge"
		site.task=row[4] if site.route=="road" else ("守住哨塔" if site.route=="tower" else "挑战精英")
		if is_rally:
			site.action="rally"
			site.name=Plan.BRIDGES[3]+"西岸"
			site.task="举旗接乡亲"
		if site.action=="station":
			site.task="点亮"+C.ZONES[site.station][0]
	return selection

func apple_spots(town: Road.Town, at: Vector2) -> PackedVector2Array:
	var receivers := PackedVector2Array()
	for side in [-1,1]:
		for offset in [Vector2(264,-24),Vector2(195,144),Vector2(206,-160),Vector2(150,0),Vector2.ZERO]:
			var p := town.ground(at+Vector2(offset.x*side,offset.y))
			if p.is_finite() and not town.path(at,p).is_empty():
				receivers.append(p)
				break
	return receivers

func prepare(town: Road.Town, site: Dictionary) -> void:
	points.clear()
	if not TRAILS.has(site.get("action")):
		return
	if site.action=="wash":
		if trail_step("wash")>=0:
			points=apple_spots(town,site.at)
		return
	if site.action!="cross":
		points.append(site.at)
		return
	if site.action=="cross":
		var b: Array=C.BRIDGES[site.bridge]
		for offset in [-0.38,0.0,0.38]:
			points.append(town.safe(C.world(b[0]+b[2]*offset,b[1])))
		return

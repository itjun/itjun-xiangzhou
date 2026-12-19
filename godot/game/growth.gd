extends RefCounted

# 每次冒险独立的卡池。奖励来源用稳定编号，读档和重试不重新抽牌。
const C := preload("res://game/catalog.gd")
const CHESTS := [0,3,4,6,11,15]
const MAX_LEVEL := 15
const SHIELD_LIMIT := 20
# 标题、说明、来源、角色（-1 为通用）、上限、插画。
const CARDS := {
	"chain":["闪电接力","飞来骨的闪电多跳一次","level",0,3,10],
	"brand":["明亮雷印","引爆雷印多造成 8 点伤害","level",0,3,11],
	"spark":["电光石火","滑步时闪电多跳一次","level",0,3,12],
	"frost":["霜花","寒气减速更强，冰冻更久","level",1,3,14],
	"shard":["碎冰","击中冻住的敌人多造成 10 点伤害","level",1,3,15],
	"frost_step":["冰雪足迹","翻滚的霜迹能冻住追兵","level",1,1,16],
	"blast":["大火花","火球的爆炸范围扩大 20%","level",2,3,18],
	"ember":["小火苗","火球引燃敌人，持续造成伤害","level",2,3,19],
	"fire_step":["流火","侧跃留下的火星接连炸开","level",2,1,20],
	"twin":["双月齐飞","每次多掷一把弯刀","level",3,1,22],
	"gust":["顺风","风刃穿透时伤害增加 5 点","level",3,3,23],
	"twister":["风之舞","侧翻后留下一道小龙卷风","level",3,1,24],
	"boots":["轻快脚步","跑动速度提高 6%","level",-1,3,4],
	"heart":["勇气果","生命上限提高 12 点，恢复 12 点","level",-1,3,5],
	"focus":["瞄得准","武器命中多造成 3 点伤害","level",-1,3,26],
	"swift":["快手","普攻间隔缩短 7%","level",-1,3,27],
	"breath":["深呼吸","闪避冷却缩短 0.1 秒","level",-1,3,28],
	"reach":["远投","武器射程增加约一成","level",-1,3,29],
	"storm":["回响雷鸣","大招最后再落下一轮闪电","station",0,1,13],
	"arc":["跳跃雷弧","飞来骨去程也能引出闪电","station",0,1,0],
	"avalanche":["冰晶迸发","碎裂的冰棱会击中更远的敌人","station",1,1,1],
	"snow":["初雪","第一片雪花就能冻住小怪","station",1,1,17],
	"bloom":["盛夏花火","每一朵火花再炸开一次","station",2,1,2],
	"wildfire":["星火相传","火球的爆炸也会点燃周围的敌人","station",2,1,21],
	"return":["追风月","大招的月牙飞出去还会飞回来","station",3,1,3],
	"fan":["满月","大招额外放出两道风刃","station",3,1,25],
	"revive":["花开不败","本次冒险倒下时自动恢复半血一次","station",-1,1,30],
	"tailwind":["乘风而行","可以连续闪避两次","station",-1,1,31],
	"echo":["晨钟","大招冷却缩短 2 秒","station",-1,1,7],
	"bubble":["泡泡盾","获得一层护盾，挡一次伤害","chest",-1,6,8],
	"tea":["暖心茶","恢复 45 点生命，满血时换护盾","chest",-1,6,32],
	"apple":["金苹果","生命上限提高 8 点，恢复 8 点","chest",-1,6,33],
	"feather":["轻风羽毛","本次冒险移动速度提高 3%","chest",-1,6,34],
	"stone":["磨刀石","本次冒险武器伤害增加 2 点","chest",-1,6,6],
	"mint":["薄荷糖","本次冒险闪避冷却缩短 0.04 秒","chest",-1,6,9],
}

var level := 1
var xp := 0
var ranks := {}
var opened := []
var pending := []
var choices := []
var is_revived := false
var lessons := []
var is_skipped := false
var seed_value := int(randi() & 0x7fffffff)

func rank(id: String) -> int:
	return ranks.get(id,0)

func threshold() -> int:
	return mini(14,level*2+1)

func earn(amount: int) -> void:
	if level>=MAX_LEVEL:
		return
	xp+=amount
	while level<MAX_LEVEL and xp>=threshold():
		xp-=threshold()
		level+=1
		pending.append("level:"+str(level))
	if level==MAX_LEVEL:
		xp=0

func has_sealed_chest(room: int) -> bool:
	return room in CHESTS and room not in opened

func open_chest(room: int) -> bool:
	if not has_sealed_chest(room):
		return false
	opened.append(room)
	pending.append("chest:"+str(room))
	return true

func source() -> String:
	return "" if pending.is_empty() else pending[0].get_slice(":",0)

func _allowed(id: String, who: int) -> bool:
	if not CARDS.has(id):
		return false
	var card: Array = CARDS[id]
	return card[2]==source() and card[3] in [-1,who] and rank(id)<card[4]

func deal(who: int, is_full: bool, shields: int) -> void:
	if pending.is_empty() or not choices.is_empty():
		return
	var pool := []
	var personal := []
	for key in CARDS:
		if not _allowed(key,who) or (key=="tea" and is_full) or (key=="bubble" and shields>=SHIELD_LIMIT):
			continue
		pool.append(key)
		if CARDS[key][3]==who:
			personal.append(key)
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value^hash(pending[0])
	while choices.size()<3 and not pool.is_empty():
		var group := personal if choices.is_empty() and not personal.is_empty() else pool
		var id: String = group[rng.randi_range(0,group.size()-1)]
		choices.append(id)
		pool.erase(id)

func take(index: int) -> String:
	if index<0 or index>=choices.size() or pending.is_empty():
		return ""
	var key: String = choices[index]
	ranks[key]=rank(key)+1
	choices.clear()
	pending.pop_front()
	return key

func snapshot() -> Dictionary:
	return {"level":level,"xp":xp,"ranks":ranks.duplicate(),"opened":opened.duplicate(),
		"pending":pending.duplicate(),"choices":choices.duplicate(),"revived":is_revived,
		"lessons":lessons.duplicate(),"skip":is_skipped,"seed":seed_value}

static func _valid_number(value, limit: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=0 and value<=limit and value==int(value)

# 只在新对象上校验，任意字段损坏都不会污染正在游玩的进度。
func restore(data: Dictionary, who: int, lights: Array) -> bool:
	if not _valid_number(data.get("level"),MAX_LEVEL) or data.level<1 or not _valid_number(data.get("seed"),0x7fffffff):
		return false
	level=int(data.level)
	if not _valid_number(data.get("xp"),0 if level==MAX_LEVEL else threshold()-1):
		return false
	xp=int(data.xp)
	seed_value=int(data.seed)
	if not data.get("ranks") is Dictionary or not data.get("revived") is bool or not data.get("skip") is bool:
		return false
	for name in ["opened","pending","choices","lessons"]:
		if not data.get(name) is Array:
			return false
	for id in data.opened:
		if not _valid_number(id,16) or int(id) not in CHESTS or int(id) in opened:
			return false
		opened.append(int(id))
	for lesson in data.lessons:
		if not lesson is String or lesson.length()>40 or lesson in lessons or lessons.size()>=150:
			return false
		lessons.append(lesson)
	is_skipped=data.skip
	var available := {"level":level-1,"chest":opened.size(),"station":lights.size()}
	for key in data.ranks:
		if not CARDS.has(key):
			return false
		var info: Array = CARDS[key]
		if info[3] not in [-1,who] or not _valid_number(data.ranks[key],info[4]) or data.ranks[key]<1:
			return false
		ranks[key]=int(data.ranks[key])
		available[info[2]]-=rank(key)
	is_revived=data.revived
	if is_revived and rank("revive")==0:
		return false
	var valid := []
	for index in range(2,level+1):
		valid.append("level:"+str(index))
	for room in opened:
		valid.append("chest:"+str(room))
	for station in lights:
		valid.append("station:"+str(int(station)))
	for ticket in data.pending:
		if not ticket is String or ticket not in valid or ticket in pending:
			return false
		pending.append(ticket)
		available[ticket.get_slice(":",0)]-=1
	for count in available.values():
		if count!=0:
			return false
	if data.choices.size() not in [0,3]:
		return false
	for key in data.choices:
		if not key is String or not _allowed(key,who) or key in choices:
			return false
		choices.append(key)
	return true

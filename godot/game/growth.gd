extends RefCounted

const C := preload("res://game/catalog.gd")
const CHESTS := [0,3,4,6,11,15]
const SHIELD_LIMIT := 20
const TYPES := ["life","attack","conquest"]
const TITLES := ["生存塔","攻击塔","征服塔"]
const COLORS := [Color("75ffac"),Color("ff836e"),Color("d59aff")]
const SECONDS := [20,30,45]
# 三类各六座。即使前五次都选了不同的征服卡，最后仍有三张可挑。
const TOWER_COUNT := 18
# 一组共用的战斗规则，卡名、所属角色和插画分别入库。不同角色的牌不能混抽。
# 效果、四个名字、说明、上限、插图
const SURVIVAL := [
	["heart",["雷光之心","冰雪之心","火焰之心","月亮之心"],"生命上限加 20，恢复 20 点",2,5],
	["ward",["闪电护盾","冰晶护盾","花火护盾","月光护盾"],"每 15 秒补一层盾，最多存一层",1,8],
	["sip",["雷印回春","融雪甘泉","暖心火苗","月牙吸血"],"武器每命中 10 次，恢复 8 点生命",1,32],
	["breath",["雷光滑步","雪球翻滚","火花轻跳","轻盈小脚"],"闪避冷却缩短 0.3 秒",1,28],
	["boots",["追电","踏雪","流星步","乘风步"],"移动速度提高 12%",2,4],
	["revive",["春雷唤醒","冰雪消融","浴火重生","月下花开"],"倒下时恢复半血，本局一次",1,30],
	["tailwind",["电光连闪","冰上连滚","火焰连跳","月影连翻"],"可以连续闪避两次",1,31],
	["rescue",["护身雷","冰雪屏障","护身花","护身月"],"受伤时用元素震开身边的追兵",1,34]
]
const ATTACK := [
	["focus",["落雷重击","凛冬雪花","炽热火球","锋利月牙"],"普通攻击伤害提高 30%",2,26],
	["swift",["飞电","急雪","流火连发","极速弯刀"],"普通攻击速度提高 25%",2,27],
	["reach",["远行飞骨","万里飞雪","飞火流星","远行月牙"],"武器飞得更远，射程增加 120",1,29],
	["size",["巨大飞骨","巨大雪花","巨大火球","巨大月轮"],"武器和命中范围扩大 40%",1,6],
	["echo",["雷鸣回声","寒潮回声","花海回声","风暴回声"],"大招冷却缩短 1 秒",2,7],
	["pierce",["穿云","破冰","穿火","破风"],"武器可以多穿过一只追兵",2,9]
]
# 专属攻击两张，征服八张。征服改变招式，每张只领一次。
const SPECIAL := [
	[
		["chain","闪电接力","飞来骨的闪电多跳两次",10],
		["brand","明亮雷印","引爆雷印多造成 16 点伤害",11],
		["spark","电光石火","滑步时闪电多跳三次",12],
		["storm","回响雷鸣","大招再落下一轮闪电",13],
		["arc","跳跃雷弧","飞来骨去程也能引出闪电",0],
		["triple","飞来骨分裂","同时掷出三把飞来骨",10],
		["companion","雷神降临","召来雷影，跟着你投出飞来骨",11],
		["orbit","环绕飞骨","两把飞来骨绕着你打追兵",12],
		["pulse","天雷阵","每隔 5 秒朝附近追兵放出连锁雷",13],
		["finish","雷印爆开","打败追兵时向周围放电",0]
	],[
		["frost","霜花","雪花减速更强，冰冻更久",14],
		["shard","碎冰","打中冻住的追兵多造成 20 点伤害",15],
		["frost_step","冰雪足迹","翻滚的霜迹能冻住追兵",16],
		["avalanche","冰晶迸发","碎裂的冰棱击中更远的敌人",1],
		["snow","初雪","第一片雪花就能冻住小怪",17],
		["triple","漫天飞雪","同时掷出三片雪花",14],
		["companion","冰雪巨人","召来冰雪巨人，跟着你投出雪花",15],
		["orbit","永久冰环","两片雪花绕着你打追兵",16],
		["pulse","寒潮来袭","每隔 5 秒冻住附近追兵",17],
		["finish","冰冻爆裂","打败追兵时炸开冰晶，冻住周围",1]
	],[
		["blast","大火花","火球的爆炸范围扩大 40%",18],
		["ember","小火苗","火球点燃追兵，持续造成伤害",19],
		["fire_step","流火","侧跃留下的火星接连炸开",20],
		["bloom","盛夏花火","大招每一朵火花再炸开一次",2],
		["wildfire","星火相传","火球的爆炸也会点燃周围的追兵",21],
		["triple","三重火球","同时扔出三个火球",18],
		["companion","火焰凤凰","召来凤凰，跟着你投出火球",19],
		["orbit","旋转火轮","两团火焰绕着你打追兵",20],
		["pulse","行走的火海","每隔 5 秒在脚下点燃一片火海",21],
		["finish","连环爆炸","打败追兵时炸开一朵火花",2]
	],[
		["gust","顺风","风刃命中多造成 8 点伤害",23],
		["twin","双月齐飞","每次多掷一把弯刀",22],
		["twister","风之舞","侧翻后留下一道小龙卷风",24],
		["return","追风月","大招的月牙飞出去还会飞回来",3],
		["fan","满月","大招多放两道风刃",25],
		["triple","三月同辉","同时掷出三把弯刀，可叠加双月",22],
		["companion","月影分身","召来分身，跟着你投出弯刀",23],
		["orbit","永恒月轮","两把弯刀绕着你打追兵",24],
		["pulse","月牙旋风","每隔 5 秒卷起一阵旋风",25],
		["finish","风起月落","打败追兵时吹开周围的敌人",3]
	]
]

static var CARDS := _library()

static func _library() -> Dictionary:
	var cards := {}
	for who in C.HEROES.size():
		var prefix: String=C.HEROES[who].id+"_"
		for row in SURVIVAL+ATTACK:
			cards[prefix+row[0]]=[row[1][who],row[2],"life" if row in SURVIVAL else "attack",who,row[3],row[4]]
		for i in SPECIAL[who].size():
			var row: Array=SPECIAL[who][i]
			cards[prefix+row[0]]=[row[1],row[2],"attack" if i<2 else "conquest",who,1,row[3]]
	return cards

var ranks := {}
var opened := []
var broken := []
var defended := []
var pending := []
var choices := []
var is_revived := false
var lessons := []
var is_skipped := false
var seed_value := int(randi() & 0x7fffffff)
var prefix := ""

func rank(id: String) -> int:
	return ranks.get(id,ranks.get(prefix+id,0))

# 每守住一座塔，只有真正选下卡片才计入难度。层级不受击杀、时间和失败次数影响。
func learned() -> int:
	return clampi(defended.size()-pending.size(),0,TOWER_COUNT)

func enemy_hp(base: int) -> int:
	return roundi(base*(1.0+0.025*learned()))

func extra_enemies(size: int, wave := 0) -> int:
	# 小队把不足一只的增量累积到下一波。满卡时平均多四分之一。
	var amount := size*learned()/(4.0*TOWER_COUNT)
	return floori(amount*(wave+1))-floori(amount*wave)

func has_sealed_chest(room: int) -> bool:
	return room in CHESTS and room not in opened

func open_chest(room: int) -> bool:
	if not has_sealed_chest(room):
		return false
	opened.append(room)
	return true

# 每组三座各有一座不同类型的塔。首座始终是最短的生存塔。
func kind(index: int) -> int:
	return tower_kind(seed_value,index)

static func tower_kind(value: int, index: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed=value+int(index/3)*701
	var start := 0 if index<3 else rng.randi_range(0,2)
	return posmod(start+index%3*(1 if rng.randi()%2 else -1),3)

func award(index: int, who: int) -> bool:
	if index<0 or index>=TOWER_COUNT or index in defended or not pending.is_empty():
		return false
	defended.append(index)
	pending.append(index)
	deal(who)
	return true

func source() -> String:
	return "" if pending.is_empty() else TYPES[kind(pending[0])]

func _allowed(id: String, who: int) -> bool:
	if not CARDS.has(id):
		return false
	var card: Array = CARDS[id]
	return card[2]==source() and card[3]==who and rank(id)<card[4]

func deal(who: int) -> void:
	prefix=C.HEROES[who].id+"_"
	if pending.is_empty() or not choices.is_empty():
		return
	var pool := []
	for key in CARDS:
		if _allowed(key,who):
			pool.append(key)
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value^hash(str(pending[0])+prefix)
	for i in 3:
		choices.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))

func take(index: int) -> String:
	if index<0 or index>=choices.size() or pending.is_empty():
		return ""
	var key: String = choices[index]
	ranks[key]=rank(key)+1
	choices.clear()
	pending.clear()
	return key

func snapshot() -> Dictionary:
	return {"ranks":ranks.duplicate(),"opened":opened.duplicate(),"broken":broken.duplicate(),
		"defended":defended.duplicate(),"pending":pending.duplicate(),"choices":choices.duplicate(),
		"revived":is_revived,"lessons":lessons.duplicate(),"skip":is_skipped,"seed":seed_value}

static func _valid_number(value, limit: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=0 and value<=limit and value==int(value)

func restore(data: Dictionary, who: int, tower_count: int, is_legacy := false) -> bool:
	if not _valid_number(data.get("seed"),0x7fffffff):
		return false
	seed_value=int(data.seed)
	prefix=C.HEROES[who].id+"_"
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
	# 旧版的经验、站点和宝箱都不能在新规则中兑换本领。
	if is_legacy:
		return _valid_number(data.get("level"),15) and data.level>=1 and _valid_number(data.get("xp"),13)
	if not data.get("defended") is Array or not data.get("broken") is Array or data.pending.size()>1:
		return false
	# 普通木箱也按本局编号保存，读档不能再领一次回血。
	for id in data.broken:
		if not _valid_number(id,4600+TOWER_COUNT*2-1) or int(id) in broken:
			return false
		broken.append(int(id))
	var available := {"life":0,"attack":0,"conquest":0}
	for id in data.defended:
		if not _valid_number(id,tower_count-1) or int(id) in defended:
			return false
		defended.append(int(id))
		available[TYPES[kind(int(id))]]+=1
	if not data.pending.is_empty():
		var ticket = data.pending[0]
		if not _valid_number(ticket,tower_count-1) or defended.is_empty() or int(ticket)!=defended[-1]:
			return false
		pending.append(int(ticket))
		available[source()]-=1
	for key in data.ranks:
		if not CARDS.has(key):
			return false
		var info: Array=CARDS[key]
		if info[3]!=who or not _valid_number(data.ranks[key],info[4]) or data.ranks[key]<1:
			return false
		ranks[key]=int(data.ranks[key])
		available[info[2]]-=rank(key)
	for count in available.values():
		if count!=0:
			return false
	is_revived=data.revived
	if is_revived and rank("revive")==0:
		return false
	deal(who)
	return choices==data.choices

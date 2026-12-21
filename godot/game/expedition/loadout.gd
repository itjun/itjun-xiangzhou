extends RefCounted

const C := preload("res://game/catalog.gd")
const Plan := preload("res://game/expedition/plan.gd")
const WEAPONS := ["飞来骨","铜铃弓","雪花镖","冰凿锤","火球","竹筒焰","圆月弯刀","纸鸢扇"]
const SKILLS := [
	["跳火","雷步","追雷"],["碎晶","冰径","雪垒"],
	["余烬","火线","花开"],["回风","风幕","合流"]
]
const DEFENSE := ["厚衣","轻鞋","藤甲","护膝","药囊","稳步"]
const OFFENSE := ["磨刃","快手","长柄"]
const RELICS := ["旧铜线","碎冰哨","陶火盆","风车叶","布腰带","旧车票","守望灯","青布巾","铜齿轮","小发条"]
const RESERVE := ["青布巾","铜齿轮","小发条"]
const SUPPLIES := ["苹果","糯米饭","竹护板","薄荷水","响铃","修理包"]
const FORGE := ["集中","扩散"]
const SPIRITS := ["雷影","冰雪巨人","凤凰","月影分身"]
const TEMP := ["竹篾衣","鼓劲","赶路"]
const NOTES := {
	"飞来骨":"去程挂雷印，回来引爆。绕到敌人另一侧，能多打一次。",
	"铜铃弓":"第一箭挂印，第二箭引爆，第三箭穿透挂印。见旧印先引爆。",
	"雪花镖":"冰屑溅向附近两人。三层寒气冻住追兵，再打一下碎冰。",
	"冰凿锤":"近身扇扫加两层寒气，满三层砸碎。挥锤前半段减伤 15%。",
	"火球":"打中后爆开，旁边两只追兵各受一半伤害。",
	"竹筒焰":"扇形连喷并减伤 15%。两秒后远端降至九成，贴近仍满伤。",
	"圆月弯刀":"穿过并推开追兵。碰墙或连推三次，触发撞墙。",
	"纸鸢扇":"两道侧风在前方相交。交点双中算一次撞墙。",
	"跳火":"雷印多传一人。只剩一个敌人时追加两成伤害。",
	"雷步":"闪避落点给最近两人挂雷印。",
	"追雷":"大招末击再落半伤雷，优先引爆雷印。",
	"碎晶":"碎冰向两侧发射半伤冰片。首领破防时补两击。",
	"冰径":"闪避留两秒冰路，减速三成。首领踩中加一层寒气。",
	"雪垒":"大招结束给 8 点盾，每场两次。",
	"余烬":"点燃时加两成伤害，接下来两秒每秒再烧两成。",
	"火线":"闪避留下两秒火线，每秒补四分之一击并点燃。",
	"花开":"大招引爆火种，每个目标额外受一击。",
	"回风":"撞墙追加半击，首领破防追加一击半。",
	"风幕":"闪避后一秒挡一枚飞弹，间隔四秒。",
	"合流":"大招先聚拢小怪。对首领积一格破防。",
	"厚衣":"生命上限加 12，立即补 12。第二层再加 8。",
	"轻鞋":"跑得快 8%，第二层共快 12%。",
	"藤甲":"每场首次挨打少受 4 点伤害，第二层少受 7 点。",
	"护膝":"闪避落地后短暂护身，下一击减伤 20% / 30%，间隔八秒。",
	"药囊":"每场首次吃苹果或饭多回 4 / 7 血。",
	"稳步":"击退距离、减速时间减少 25% / 40%。",
	"磨刃":"每层普攻伤害加 10%。","快手":"每层攻击速度加 6%。","长柄":"每层攻击范围加 8%。",
	"集中":"每次出手对首个目标多打两成基础伤害。",
	"扩散":"同一目标每挨三击，溅射两人 75%。落单补 30%。",
	"旧铜线":"跳火后返还原目标的雷印，间隔三秒。",
	"碎冰哨":"碎冰给 4 点盾，间隔十二秒，每场至多 8 点。",
	"陶火盆":"火种随击败传给两人。首领连续燃烧三秒再爆一次。",
	"风车叶":"撞墙令大招快一秒，首领破防快两秒。间隔四秒。",
	"青布巾":"每场第一次闪避，无敌时间多 0.15 秒。",
	"铜齿轮":"每场第一次放大招，冷却缩短 2 秒。",
	"小发条":"每场头五秒的普攻攻速加 12%。",
	"布腰带":"每次开战获得 6 点盾。","旧车票":"挡一次致命伤，保留 20 血，随后撕票。",
	"守望灯":"受伤跌破三成血时弹开追兵并给 12 盾，每场一次，每局两次。",
	"苹果":"立即补 15 血，不占口袋。满血改得本场 5 盾。",
	"糯米饭":"有敌人时站稳 1.5 秒补 25 血。被打断不消耗。",
	"竹护板":"本场下一次受击抵消最多 18 点。",
	"薄荷水":"解除减速，四秒内不再减速。",
	"响铃":"引走小怪四秒，并消除最近一枚飞弹。",
	"修理包":"修复 30 点塔耐久。没有塔时给 10 点盾。",
	"竹篾衣":"下场开战加 8 盾。","鼓劲":"下场首次大招伤害加 15%。","赶路":"下场前五秒移速加 10%。"
}

var hero_id: int
var weapon: int
var hp: int
var shield := 0
var ranks := {}
var relics: Array = []
var spent: Array = []
var upgrade := ""
var pocket := ""
var reserve := ""
var starlight := 0
var star_level := 0
var unlocked_weapons: Array[int] = []
var homes := []
var enhanced := false

func star_next() -> int:
	return 4+int((star_level+1)/2)

func unlock() -> void:
	if unlocked_weapons.size()==1:
		unlocked_weapons.append(hero_id*2+1)

func use_first() -> void:
	pocket=reserve
	reserve=""

func store(key: String) -> void:
	if pocket=="":
		pocket=key
	else:
		reserve=key

func shield_limit() -> int:
	return 30 if 15 in homes else 25
var temporary: Array = []
var mastery := 0
var extras := 0
var lights_used := 0
var is_rerolled := false

func _init(id := 0, alternative := false) -> void:
	hero_id=id
	weapon=id*2+int(alternative)
	unlocked_weapons.append(id*2)
	if alternative:
		unlock()
	hp=maximum()

func rank(key: String) -> int:
	return ranks.get(key,0)

func skill_factor(key: String) -> float:
	return 1.0+0.15*maxi(0,rank(key)-1)

func maximum() -> int:
	return C.HEROES[hero_id].hp+(8 if 3 in homes else 0)+2*int(1 in homes)+2*int(6 in homes)+2*int(17 in homes)+[0,12,20][rank("厚衣")]

func speed() -> int:
	return roundi(C.HEROES[hero_id].speed*(1.04 if 4 in homes else 1.0)*[1.0,1.08,1.12][rank("轻鞋")])

func heal(amount: int) -> void:
	hp=mini(maximum(),hp+amount)

func protect(amount: int) -> void:
	shield=mini(shield_limit(),shield+amount)

func owns(id: String) -> bool:
	return id in relics

func eligible(items: Array, excluded := []) -> Array:
	var result := []
	for key in items:
		if key in excluded or key in relics or key in spent:
			continue
		if key in RELICS:
			if RELICS.find(key)<4 and RELICS[hero_id]!=key:
				continue
			if key=="旧铜线" and not rank("跳火"):
				continue
		elif rank(key)>=(3 if key in SKILLS[hero_id] else 2):
			continue
		result.append(key)
	return result

func _pick(stream: RandomNumberGenerator, pool: Array, picked: Array) -> String:
	var options := eligible(pool,picked)
	if options.is_empty():
		return ""
	return options[stream.randi_range(0,options.size()-1)]

func _fill(stream: RandomNumberGenerator, result: Array, pool: Array, limit: int) -> void:
	for item in Plan.shuffled(eligible(pool,result),stream):
		if result.size()>=limit:
			break
		result.append(item)

func _free_pick(stream: RandomNumberGenerator, stage: int, result: Array) -> String:
	var roll := stream.randi_range(1,100)
	if stage<3 and roll>98:
		roll=1
	if roll>98:
		var a := _pick(stream,DEFENSE,result)
		var b := _pick(stream,OFFENSE,result)
		if a!="" and b!="":
			return a+"+"+b
	if roll>90:
		var known: Array= SKILLS[hero_id].filter(func(k): return rank(k)>0)
		var up := _pick(stream,known,result)
		if up!="":
			return up
	if roll>65:
		var skill := _pick(stream,SKILLS[hero_id],result)
		if skill!="":
			return skill
	return _pick(stream,DEFENSE+OFFENSE,result)

func draft(plan: Plan, kind: String, redraw := false) -> Array:
	var stream := plan.rng("draft/%s/%d"%[kind,int(redraw)])
	var result := []
	match kind:
		"basic":
			var fresh: Array= SKILLS[hero_id].filter(func(k): return not rank(k))
			_fill(stream,result,fresh,1)
			_fill(stream,result,SKILLS[hero_id],1)
			_fill(stream,result,OFFENSE,1)
			_fill(stream,result,DEFENSE,2)
			var third := _free_pick(stream,plan.stage,result)
			if third!="":
				result.append(third)
		"survive":
			_fill(stream,result,DEFENSE,3)
		"attack":
			_fill(stream,result,OFFENSE,3)
			_fill(stream,result,SKILLS[hero_id],3)
		"summon":
			result=Plan.shuffled(SPIRITS,stream).slice(0,3)
		"forge":
			return FORGE.duplicate()
		"gift":
			_fill(stream,result,[RELICS[hero_id],"布腰带"],2)
			# 不重复发已有遗物，也不为了凑两项而提升稀有度。
			_fill(stream,result,RESERVE,2)
			return result
		"elite":
			for i in 2:
				var roll := stream.randi_range(1,100)
				var target := "守望灯" if roll>98 else "旧车票"
				if roll>85 and not eligible([target],result).is_empty():
					result.append(target)
				else:
					_fill(stream,result,[RELICS[hero_id],"布腰带"],i+1)
				_fill(stream,result,RESERVE,i+1)
			return result
	_fill(stream,result,DEFENSE+OFFENSE,3)
	_fill(stream,result,TEMP,3)
	return result

func grant(key: String) -> void:
	if "+" in key:
		for part in key.split("+"):
			grant(part)
	elif key in RELICS:
		if not owns(key) and relics.size()<5:
			relics.append(key)
	elif key in FORGE:
		upgrade=key
	elif key in SPIRITS or key in TEMP:
		temporary.append(key)
	elif key in DEFENSE or key in OFFENSE or key in SKILLS[hero_id]:
		var old := maximum()
		ranks[key]=mini(3 if key in SKILLS[hero_id] else 2,rank(key)+1)
		heal(maximum()-old)

func rarity(key: String) -> String:
	if key in FORGE:
		return "武器改造"
	if key in TEMP or key in SPIRITS:
		return "下次战斗"
	if "+" in key or key=="守望灯":
		return "传说"
	if key=="旧车票" or key in SKILLS[hero_id] and rank(key)>0:
		return "史诗"
	if key in RELICS or key in SKILLS[hero_id] or key in ["修理包","响铃"]:
		return "稀有"
	return "普通"

func describe(key: String) -> String:
	if "+" in key:
		return "同时获得"+key.replace("+","和")+"各一层。"
	if key in SPIRITS:
		return "下场战斗"+key+"助战十秒，"+["集中追击最近的敌人。","优先帮你打精英。","优先清理投手。","优先打跑得快的追兵。"][SPIRITS.find(key)]
	var detail: String=NOTES.get(key,"")
	if rank(key)>0 and key in SKILLS[hero_id]:
		detail+=" 升级后"+("额外补%d%%一击。"%(rank(key)*10) if key in ["雷步","风幕","合流"] else "效果提升%d%%。"%(rank(key)*15))
	return detail

func snapshot() -> Dictionary:
	return {"reserve":reserve,"starlight":starlight,"star_level":star_level,"unlocked_weapons":unlocked_weapons.duplicate(),
		"homes":homes.duplicate(),"enhanced":enhanced,"hero":hero_id,"weapon":weapon,"hp":hp,"shield":shield,"ranks":ranks.duplicate(),
		"relics":relics.duplicate(),"spent":spent.duplicate(),"upgrade":upgrade,"pocket":pocket,
		"temporary":temporary.duplicate(),"mastery":mastery,"extras":extras,"lights_used":lights_used,"is_rerolled":is_rerolled}

func restore(data: Dictionary) -> bool:
	if data.get("hero")!=hero_id or data.get("weapon")!=weapon:
		return false
	if data.get("reserve") not in SUPPLIES.slice(1)+[""] or not data.get("enhanced") is bool:
		return false
	if data.get("unlocked_weapons") not in [[hero_id*2],[hero_id*2,hero_id*2+1]] or weapon not in data.unlocked_weapons:
		return false
	if not data.get("homes") is Array or data.homes.size()>18:
		return false
	for id in data.homes:
		if not id is int or id not in range(18) or data.homes.count(id)!=1:
			return false
	for field in ["starlight","star_level","hp","shield","mastery","extras","lights_used"]:
		if not data.get(field) is int or data[field]<0:
			return false
	if not data.get("ranks") is Dictionary or not data.get("is_rerolled") is bool or not data.get("spent") is Array:
		return false
	for key in data.ranks:
		if key not in SKILLS[hero_id]+DEFENSE+OFFENSE or not data.ranks[key] is int or data.ranks[key]<1 or data.ranks[key]>(3 if key in SKILLS[hero_id] else 2):
			return false
	for field in ["relics","spent","temporary"]:
		if not data.get(field) is Array or data[field].size()>(5 if field=="relics" else 4):
			return false
		for item in data[field]:
			if not item is String:
				return false
			if field=="relics" and (data[field].count(item)>1 or item in data.get("spent",[]) or item in RELICS.slice(0,4) and item!=RELICS[hero_id]):
				return false
			if item not in (TEMP+SPIRITS if field=="temporary" else RELICS):
				return false
	if data.get("pocket") not in SUPPLIES.slice(1)+[""] or data.get("upgrade") not in FORGE+[""]:
		return false
	for field in snapshot():
		if field=="unlocked_weapons":
			unlocked_weapons.assign(data[field])
		elif field!="hero":
			set(field,data[field])
	return star_level<=40 and starlight<star_next() and hp<=maximum() and shield<=shield_limit() and mastery<=10 and extras<=2 and lights_used<=2 and relics.size()<=5


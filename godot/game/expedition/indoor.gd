extends RefCounted

const C := preload("res://game/catalog.gd")
const Kit := preload("res://game/expedition/loadout.gd")
# 每个地点的选择都落到这一局的补给、机关或下一场战斗。
const ITEMS := ["绷带","推车把手","庭院钥匙","木哨","草捆","保险丝","钟摆","木盾","药草",
	"面包","诱饵","水闸扳手","修桥木板","灯油","热汤","护甲补片","车票纪念章","车票"]
const ACTIONS := [
	["用绷带包扎","绑好护臂"],
	["从上巷推车","从下巷推车"],
	["拿庭院钥匙"],
	["吹响哨子","带走响铃"],
	["草捆放左边","草捆放右边"],
	["请师傅修哨塔","包好护腕"],
	["装好钟摆"],
	["随身带木盾","路口架木盾"],
	["敷药草","缝护膝"],
	["吃面包","带糯米饭"],
	["上巷放诱饵","下巷放诱饵"],
	["打开左闸","打开右闸"],
	["加固左栏","加固右栏"],
	["给灯加油","取修理包"],
	["喝碗热汤","拿护具"],
	["缝上补片","带竹护板"],
	["盖个纪念章","换响铃"],
	["核票上站台"]
]
const DETAILS := [
	"恢复三成生命，或给下一场战斗备一面 15 点护盾。",
	"上巷去庄园西北边的水池，下巷去东南边的水池。两边都能洗手分苹果。",
	"钥匙能打开庄园庭院的近路。",
	"听声辨认下一场追兵来的方向，也可以带走响铃。",
	"选草捆的位置。下一战没有草捆时，它能引开最先来的两只追兵。",
	"请师傅修好电路，下一座哨塔能挡住第一次攻击。包好护腕给下一战 8 点盾。",
	"下一战第一次大招，冷却少两秒。",
	"随身带能挡一次伤害，最多 18 点。架在路口能把第一波小怪拦住两秒。",
	"敷药恢复三成生命，护膝给下一场战斗 15 点盾。",
	"面包立即补 15 血。糯米饭能在战斗中补 25 血。",
	"引开下场最先出现的两只追兵，持续四秒。",
	"选好下一座水闸的方向。开闸能冲开追兵，让木门怪转身。",
	"选一边加固桥栏。桥头决战时靠近桥栏，能拦住队长。",
	"点灯让下一场普通战一定有红箱。修理包能修塔，也可换护盾。",
	"热汤恢复三成生命，护具给下一场战斗 15 点盾。",
	"补片在下一场给你 10 点盾。竹护板能抵挡一次攻击。",
	"盖章在首领战加 10 点盾。响铃能引走小怪四秒。",
	"三座电站都亮了。大脚怪先跺脚再冲刺，半血后会连冲两次。"
]

# 选支屋会跳过这一场战斗，交代本来的任务怎么接着往下走。
static func story_line(plan, id: int) -> String:
	if plan.route!="house" or plan.side!=id:
		return ""
	match plan.story:
		0: return "果农接过车，沿你选的巷子把苹果送到庄园。"
		1: return {2:"岗亭的老伯帮忙把钟摆送上高台。",3:"裁缝把修好的发条缝在布袋里，交给了你。",4:"药房的阿姨替你试钟，听到多出来的一拍。"}[plan.stage]
		2: return "店主带乡亲从后巷绕到了路口。" if plan.stage==3 else "乡亲接班守桥，你可以歇一会儿。"
		3: return {3:"面包师傅去水车旁接好了第二路电。",4:"工具房的师傅修好了摩天轮。",5:"裁缝拉下总闸，乐园亮了起来。"}[plan.stage]
		4: return "从后门穿过站前街，前面就是候车大厅。"
	return ""

static func details(plan, id: int) -> String:
	var line := story_line(plan,id)
	return DETAILS[id] if line.is_empty() else line+"\n"+DETAILS[id]

const TREASURE := [2,5,11,12,13,16]
const REST := [0,8,9,14]

static func pocket(room: int, index: int) -> String:
	if index!=1:
		return ""
	return {3:"响铃",9:"糯米饭",13:"修理包",15:"竹护板",16:"响铃"}.get(room,"")

static func use(room: int, index: int, kit: Kit, flags: Dictionary) -> void:
	var item := pocket(room,index)
	if item!="":
		kit.pocket=item
		return
	match room:
		0,8,14:
			if index==0:
				kit.heal(roundi(kit.maximum()*0.3))
			else:
				flags.shield=mini(25,flags.get("shield",0)+15)
		1: flags.lane=index
		2: flags.key=true
		3: flags.scout=true
		4: flags.hay=index
		5:
			if index==0:
				flags.fuse=true
			else:
				flags.shield=mini(25,flags.get("shield",0)+8)
		6: flags.pendulum=true
		7: flags["ward" if index==0 else "barricade"]=true
		9: kit.heal(15)
		10: flags.lure=index
		11: flags.valve=index
		12: flags.rail=index
		13: flags.oil=true
		15: flags.shield=mini(25,flags.get("shield",0)+10)
		16: flags.stamp=true
		17: flags.ticket=true


extends SceneTree

const Plan := preload("res://game/expedition/plan.gd")
const Field := preload("res://game/expedition/field.gd")
const Kit := preload("res://game/expedition/loadout.gd")
var checks := 0
var failures := 0

func check(is_ok: bool, label: String) -> void:
	checks+=1
	if not is_ok:
		failures+=1
		if failures<12:
			printerr(label)

func check_draft() -> void:
	var rates := {"稀有":0,"史诗":0,"传说":0}
	for n in 4000:
		var plan := Plan.new(0,2,n,-1,"elite")
		var kit := Kit.new(n%4)
		var options := kit.draft(plan,"elite")
		check(options.size()==2 and options[0]!=options[1],"精英遗物二选一")
		var tier := kit.rarity(options[0])
		rates[tier]+=1
		var common := kit.draft(plan,"basic")
		check(kit.rarity(common[2])!="传说" and common[1] in Kit.DEFENSE,"前两关不出传说且必有生存位")
		check("旧铜线" not in options,"还不会跳火时不发旧铜线")
		kit.grant("布腰带")
		kit.grant("青布巾")
		kit.spent.append("旧车票")
		var relics := kit.draft(plan,"elite")
		check(relics.size()==2 and relics[0]!=relics[1] and relics.all(func(key):return not kit.owns(key) and key!="旧车票"),"旧车票撕掉后仍能给足两项")
		var guaranteed := kit.draft(plan,"gift")
		check(guaranteed.size()==2 and guaranteed.all(func(key):return kit.rarity(key)=="稀有"),"保底只出适配稀有遗物")
		if n<128:
			var team := kit.draft(plan,"summon")
			check(team.size()==3 and team.all(func(key):return key in Kit.SPIRITS and team.count(key)==1),"召唤三选一")
	print("精英首项，4000 个种子　",rates)
	check(absf(rates["稀有"]/4000.0-0.85)<0.025 and absf(rates["传说"]/4000.0-0.02)<0.012,"稀有度分布")

func _initialize() -> void:
	check_draft()
	var posts := {}
	var boxes := {}
	for n in 1000:
		var id := n%5
		var level: int= 1+(n/5)%Plan.LENGTH[id]
		var station: int=Plan.C.STATIONS[n%3] if id==4 and level in [2,3,4] else -1
		var route: String=["road","elite","tower"][n%3] if level in Plan.RISKS[id] else "road"
		var plan := Plan.new(id,level,n,station,route)
		var field := Field.new(plan,n%2)
		var same := Field.new(plan,n%2)
		check(field.connected(),"地点不可达 "+plan.tag)
		check(field.covers==same.covers and field.chest==same.chest and field.post==same.post and field.goal==same.goal,"地形复现")
		var arrivals := field.arrivals(plan,0,field.start_at,7)
		check(arrivals.size()==7 and arrivals.all(func(p):return Field.area_distance(p,field.start_at)>=365 and field.free_at(p)),"出生安全距离")
		if plan.is_elite and plan.elite==1:
			check(plan.mechanism()=="水闸","木门怪必须有水闸")
		if field.cart!=Vector2.ZERO and field.chest!=Vector2.ZERO:
			check(absf(field.cart.y-field.chest.y)>=90,"红箱避开护送路")
		if field.goal!=Vector2.ZERO and field.lever==Vector2.ZERO:
			check(field.goal.distance_to(field.start_at)>117,"拿取物不能被出生人物遮住")
		if field.chest!=Vector2.ZERO:
			boxes[field.chest]=true
		if field.post!=Vector2.ZERO:
			posts[field.post]=true
		if plan.is_boss or plan.is_elite or plan.is_tower or plan.is_indoor_only:
			continue
		for w in plan.wave_count:
			var wave := plan.wave(w)
			var cost := 0
			var hp := 0
			for kind in wave:
				cost+=Plan.MONSTERS[kind].cost
				hp+=Plan.MONSTERS[kind].hp
			check(cost==plan.budget and wave.size()==cost-2,"威胁点与只数")
			check(hp in ([1625,1700] if cost==7 else [2000,2075]),"血池独立")
			check(wave==plan.wave(w),"随机流隔离")
	check(boxes.size()>100 and posts.size()>25,"宝箱和塔的位置随种子变化")
	var kit := Kit.new()
	var mission := Plan.new(4,4,3027,7)
	for state in 729:
		kit.ranks.clear()
		var count := 0
		var number := state
		for key in Kit.DEFENSE:
			kit.ranks[key]=number%3
			count+=number%3
			number/=3
		if count>6:
			continue
		var options := kit.draft(mission,"survive")
		check(options.size()==3 and options.all(func(k):return k in Kit.DEFENSE and kit.rank(k)<2 and options.count(k)==1),"连续选生存卡")
	for id in 4:
		kit=Kit.new(id)
		for k in Kit.SKILLS[id]:
			kit.grant(k)
		check(kit.draft(mission,"basic")[0] in Kit.SKILLS[id],"技能满格升原位")
		for k in Kit.SKILLS[id]:
			kit.grant(k)
			kit.grant(k)
		check(kit.draft(mission,"basic")[0] in Kit.OFFENSE,"技能满级退回通用攻击")
		for n in 250:
			var offers := kit.draft(Plan.new(0,3,n),"basic")
			check(offers.size()==3 and offers[1] in Kit.DEFENSE,"生存位保底")
	print("Expedition: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

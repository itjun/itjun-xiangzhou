extends SceneTree

# 用固定反应间隔的模拟玩家跑实战。只移动、攻击、施法、互动和闪避，不修改敌我生命或跳波。
const Run := preload("res://game/expedition/run.gd")
const Kit := Run.Kit
const Plan := Run.Plan
const Battle := Run.Battle
const W := Battle.Weapons
const Field := Battle.Field
const Foe := Battle.Foe
const DT := 1.0/60.0
var checks := 0
var failures := 0
var course := Vector2.ZERO

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _toward(b: Battle, to: Vector2) -> Vector2:
	var start := b.hero.pos
	if not b.field.can_see(start,to,Field.BODY):
		to=b.field.ahead(start,b.field.path(start,to))
	return ((to-start)/Field.PLANE).normalized()

func _avoid(b: Battle, z: Foe) -> Vector2:
	var away := ((b.hero.pos-z.pos)/Field.PLANE).normalized()
	var best := Vector2.ZERO
	var score := -INF
	for offset in [1.57,-1.57,0.0,0.78,-0.78,2.36,-2.36,3.14]:
		var dir := away.rotated(offset)
		var pt: Vector2=b.field.ray_end(b.hero.pos,dir*Field.PLANE*191)
		var value := Field.area_distance(b.hero.pos,pt)
		if b.is_defending and not b.field.in_ring(pt):
			value-=105
		for other: Foe in b.enemies:
			if other.windup>0 and other.in_danger(pt):
				value-=180
		value-=absf(Field.area_distance(z.pos,pt)-W.reach(b)*0.57)*0.38
		if value>score:
			score=value
			best=dir
	return best

func decide(b: Battle) -> Vector2:
	var pt := b.hero.pos
	var tower := b.is_defending
	var nearest: Foe=b.nearest(pt,1900,[],false)
	var target := nearest
	var count := 0
	var radius := W.cast_radius(b)
	for z: Foe in b.enemies:
		if z.windup>0 and z.windup<=0.30 and z.in_danger(pt) and b.dodge<=0:
			var dir := _avoid(b,z)
			if b.dodge_cd<=0:
				b.evade(dir)
			return dir
		if Field.area_distance(pt,z.pos)<radius:
			count+=1
		if z.is_breaker and tower and Field.area_distance(b.field.post,z.pos)<320:
			target=z
	if b.cooldown<=0 and (count>=2 or count>0 and (b.plan.is_boss or b.plan.is_elite or b.enemies.size()==1)):
		W.cast(b)
		if not b.plan.town:
			W.cast(b)
	if not nearest:
		if tower or b.plan.is_tower and b.wave==2:
			var post := b.field.post if b.plan.town else b.field.start_at
			return _toward(b,post) if pt.distance_to(post)>42 else Vector2.ZERO
		return Vector2.ZERO
	if b.machine!=Vector2.ZERO and Field.area_distance(pt,b.machine)<140 and b.charge_cd<=0:
		b.use_machine()
	var dist := Field.area_distance(pt,target.pos)
	var toward := ((target.pos-pt)/Field.PLANE).normalized()
	var aim := minf(255,W.reach(b)*0.68)
	if b.kit.weapon==7:
		aim=190
	if b.kit.weapon==5:
		aim=117
	var direction := Vector2.ZERO
	if dist>aim+18 or not b.field.can_see(pt,target.pos):
		direction=_toward(b,target.pos)
	elif dist<aim*0.54 and not tower:
		direction=-toward
		if not b.field.free_at(pt+direction*Field.PLANE*48):
			direction=toward.orthogonal()
	elif target.is_guarded and target.expose<=0:
		direction=toward.orthogonal()
	if tower and not b.field.in_ring(pt+direction*Field.PLANE*50):
		return _toward(b,b.field.post if b.plan.town else b.field.start_at)
	return direction

func clear(b: Battle) -> void:
	course=Vector2.ZERO
	for frame in 60*240:
		if b.is_cleared or b.kit.hp<=0:
			break
		if frame%6==0:
			course=decide(b)
		b.update(DT,course,true,false)
		b.sounds.clear()

func trial(weapon: int, chapter: int, stage: int, mode: String, number: int) -> String:
	var k := Kit.new(weapon/2,weapon%2==1)
	k.mastery=mini(stage-1,Plan.LAST_DRAFT[chapter])
	if stage>1:
		k.grant(Kit.SKILLS[k.hero_id][0])
	if stage>3:
		k.grant("集中" if stage==Plan.LENGTH[chapter] else "扩散")
		k.grant(Kit.RELICS[k.hero_id])
	var b := Battle.new(Plan.new(chapter,stage,number,-1,mode),k)
	clear(b)
	var state := ""
	if not b.is_cleared:
		state="倒" if k.hp<=0 else "超时"
	if b.is_failed:
		state+="失守"
	return "%d/%d%s"%[roundi(b.time),k.maximum()-k.hp,state]

func metrics(n: int) -> void:
	print("种子 ",n,"   秒/扣血   开局  中段  末段  守塔  精英  苹果  钟楼  大桥  乐园  电车")
	for weapon in 8:
		var result := [Kit.WEAPONS[weapon]]
		for stage in [1,3,4]:
			result.append(trial(weapon,0,stage,"road",n))
		for risk in ["tower","elite"]:
			result.append(trial(weapon,0,2,risk,n))
		for id in 5:
			result.append(trial(weapon,id,Plan.LENGTH[id],"road",n))
		print("  ".join(result))

func walk(run: Run, target: Vector2) -> bool:
	var inside := run.phase=="inside"
	var terrain = run.room if inside else run.battle.field
	var start := run.position_inside if inside else run.battle.hero.pos
	var path: PackedVector2Array=terrain.path(start,target)
	var scale := Vector2(1,0.7) if inside else Field.PLANE
	for i in 450:
		if inside and run.can_interact_inside():
			run.interact()
			return true
		if not inside and (run.near_box() if target==run.battle.field.chest else run.battle.can_finish()):
			if target==run.battle.field.chest:
				run.interact()
			else:
				run.exit_field()
			return true
		var at := run.position_inside if inside else run.battle.hero.pos
		var step: Vector2=terrain.steer(at,path)
		run.update(DT,(step/scale/(run.kit.speed()*DT)).limit_length(),false,false)
	return false

func pick(run: Run, priority: Array) -> void:
	for key in priority:
		if key in run.options:
			run.choose(run.options.find(key))
			return
	run.choose(0)

func journey(story: int, weapon: int, number: int, risk: bool) -> bool:
	var run := Run.new(story,weapon/2,weapon%2==1,false,number)
	var log_lines := []
	var k := run.kit
	for step in 105:
		match run.phase:
			"intro","boss": run.choose(0)
			"station": run.choose(number%run.options.size())
			"fork": pick(run,["tower","elite","road"] if risk else ["house","road"])
			"inside":
				if not walk(run,run.room.loot):
					check(false,"室内无法靠近 "+str(run.room_id))
					return false
			"house": run.choose(0)
			"box": pick(run,["苹果","竹护板","修理包","响铃"])
			"swap": run.choose(0)
			"draft":
				pick(run,["厚衣",Kit.SKILLS[k.hero_id][0],"磨刃","藤甲","快手","轻鞋","布腰带","扩散","回风"])
			"fight":
				var b := run.battle
				if not b.is_cleared:
					course=Vector2.ZERO
					for frame in 60*230:
						if frame%6==0:
							course=decide(b)
							if k.pocket=="竹护板" or k.pocket=="修理包" and (not b.plan.is_tower or b.tower_hp<=68) or k.pocket=="响铃" and b.enemies.size()>=4:
								b.use_item()
						run.update(DT,course,true,false)
						b.sounds.clear()
						if b.is_cleared or run.phase!="fight":
							break
					var kind := "key" if b.plan.is_elite and b.plan.stage==1 else b.plan.route
					log_lines.append("%s%d秒/%d血"%[kind,roundi(b.combat_seconds),k.hp])
					if not b.is_cleared and run.phase!="lost":
						check(false,"战斗卡住 "+b.plan.tag)
						return false
					continue
				if b.field.chest!=Vector2.ZERO and not b.is_box_open:
					if not walk(run,b.field.chest):
						check(false,"开箱路径 "+b.plan.tag)
						return false
				elif b.field.goal!=Vector2.ZERO:
					if not walk(run,b.field.goal):
						check(false,"剧情物路径 "+b.plan.tag)
						return false
				else:
					run.exit_field()
			"won","lost":
				print(Plan.Stories.TITLES[story]," ",Kit.WEAPONS[weapon]," #",number," ",run.phase," ",log_lines)
				if run.phase=="won":
					check(run.history.size()==Plan.LENGTH[story] and run.kit.mastery==Plan.LAST_DRAFT[story],"打完故事应有的过关奖励")
					check(run.kills>1 and k.hp>0,"存活通关")
				return run.phase=="won"
	check(false,"流程没有结束 "+str(run.stage)+" "+run.phase)
	return false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0]=="metrics":
		for code in args.slice(1):
			metrics(int(code))
	elif not args.is_empty() and args[0]=="survey":
		# 长测单独运行。每个故事、武器各走两条偏高风险的路线和一条偏休息的路线。
		var wins := 0
		for story in Plan.LENGTH.size():
			for weapon in Kit.WEAPONS.size():
				for number in [137,3787,53241]:
					if journey(story,weapon,number+story*91,number!=3787):
						wins+=1
		print("完整故事通关 ",wins," / ",Plan.LENGTH.size()*Kit.WEAPONS.size()*3,"，流程错误 ",failures)
	else:
		for i in 8:
			var chapter: int=[3,0,1,4,2,0,3,4][i]
			var number := 3027+i*97
			check(journey(chapter,i,number,i%3!=0),"标准难度实战 "+Kit.WEAPONS[i])
		print("Fieldplay: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)


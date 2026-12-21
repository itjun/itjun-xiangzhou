extends SceneTree

const Run := preload("res://game/expedition/run.gd")
const Plan := Run.Plan
const Progress := Run.Progress
const Journey := Progress.Journey
var failures := 0
var checks := 0
var seen := {}
var orders := {}
var file: FileAccess
var path := ""

func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		if failures<=8:
			printerr(label)
	return ok

func round_trip(run: Run) -> void:
	var state := run.snapshot()
	var copy := Run.new()
	var result := copy.restore(state.duplicate(true))
	if not check(result,"还原失败 %d %d %s"%[run.story,run.stage,run.phase]):
		return
	check(state==copy.snapshot(),"还原不一致 "+run.phase)
	if run.phase in ["fight","draft","box","station","swap"]:
		check(Progress.store(path,run),"写入失败")
		var loaded := Progress.unpack(Journey.read(path))
		check(loaded==state,"文件还原 "+run.phase)

func play(id: int, n: int) -> void:
	var run := Run.new(id,n%4,n%2==0,false,101+n)
	var draws := 0
	var risk := 0
	var trace := []
	for i in 90:
		if n<2 and run.phase!="won":
			round_trip(run)
		match run.phase:
			"intro","boss": run.choose(0)
			"station":
				run.choose((n if run.stage==2 else n/3)%run.options.size())
			"fork":
				run.choose(0 if n%2==0 else run.options.size()-1)
			"inside":
				seen[run.room_id]=true
				run.position_inside=run.room.loot
				run.interact()
			"house":
				run.choose((n+run.room_id)%run.options.size())
			"fight":
				var b := run.battle
				if b.wave==0 and not b.is_cleared:
					for frame in 96:
						run.update(1.0/60,Vector2.ZERO,frame>75,false)
						if frame==74 and run.plan.is_boss and run.story==3:
							check(b.enemies.size()==3 and b.enemies.filter(func(z):return z.is_fake).size()==2,"捣蛋鬼和两个影子")
					if n==0:
						round_trip(run)
					if b.field.chest!=Vector2.ZERO and not run.plan.is_tower:
						b.hero.pos=b.field.chest
						run.interact()
						continue
				# 流程测试只跳过耗时的输出循环，波次和结算仍走正式接口。
				for tick in 250:
					for z in b.enemies:
						b.strike(z,100000)
					run.update(0.25,Vector2.ZERO,false,false)
					if b.is_cleared:
						break
				if run.phase=="fight":
					if not check(b.is_cleared,"无法结束 "+run.plan.tag):
						return
					if b.field.goal!=Vector2.ZERO:
						b.hero.pos=b.field.goal
					run.exit_field()
			"swap": run.choose(0)
			"box": run.choose(0)
			"draft":
				var kind: String=run.rewards[0]
				trace.append(kind)
				if not check(not run.options.is_empty(),"奖励池抽空 "+kind):
					return
				if kind=="basic":
					draws+=1
					if not run.kit.is_rerolled:
						run.reroll()
						if n==0:
							round_trip(run)
				if kind in ["elite","attack","survive","summon"]:
					risk+=1
				run.choose(0)
			"won":
				check(draws==Plan.LAST_DRAFT[id] and run.history.size()==Plan.LENGTH[id],"选卡和关数")
				check(risk<=2 and run.kit.extras==risk,"岔路次数")
				check(trace.count("forge")==1 and trace.count("gift")==1,"第三关保底")
				if id==4:
					orders[str(run.lights)]=true
					check(run.lights.size()==3,"三站亮灯")
				return
			_:
				check(false,"意外状态 "+run.phase)
				return
	check(false,"故事未完成 "+str(id))

func loss() -> void:
	for family in [true,false]:
		var run := Run.new(0,3,false,family,621)
		run.choose(0)
		run.battle.hurt(900,Vector2.ZERO)
		run.update(0.1,Vector2.ZERO,false,false)
		check(run.phase=="lost","倒下")
		Progress.store(path,run)
		var data := Progress.unpack(Journey.read(path))
		if family:
			var copy := Run.new()
			check(copy.restore(data),"亲子模式恢复")
			copy.retry()
			check(copy.kit.hp==90 and copy.phase=="fight" and copy.retries==1,"亲子重试")
		else:
			check(data.is_empty(),"标准模式终止")

func invalid_state() -> void:
	var run := Run.new(0,1,false,false,71)
	run.choose(0)
	var saved := run.snapshot()
	for pair in [["story",9],["room_id",20],["seed_value",-1],["history",[{}]],["flags",{"valve":"?"}],
			["rooms",[-1]],["lights",[0,1]],["rewards",["?"]],["route","else"],["checkpoint",{"build":false}]]:
		var bad := saved.duplicate(true)
		bad[pair[0]]=pair[1]
		check(not Run.new().restore(bad),"损坏字段 "+pair[0])
	for field in ["shots","trails","pending_skill","enemies"]:
		var bad := saved.duplicate(true)
		bad.battle[field]=[{}]
		check(not Run.new().restore(bad),"错误战斗字段 "+field)
	Progress.store(path,run)
	var corrupt := Journey.read(path)
	corrupt.state=corrupt.state.left(-8)
	check(Progress.unpack(corrupt).is_empty(),"截断进度不能加载")
	for index in 8:
		var live := Run.new(0,index/2,index%2==1,false,921)
		live.choose(0)
		live.kit.grant(Run.Kit.SKILLS[live.kit.hero_id][1])
		for i in 110:
			live.update(1.0/60,Vector2.ZERO,true,false)
		Run.Battle.Weapons.cast(live.battle)
		Run.Battle.Weapons.cast(live.battle)
		live.battle.evade(Vector2.RIGHT)
		live.update(1.0/60,Vector2.ZERO,false,false)
		round_trip(live)
		var again := Run.new()
		if check(again.restore(live.snapshot()),"战斗中重新打开"):
			for i in 90:
				live.update(1.0/60,Vector2.ZERO,true,false)
				again.update(1.0/60,Vector2.ZERO,true,false)
			check(again.snapshot()==live.snapshot(),"续玩后伤害、飞弹和大招逐帧一致 "+str(index))
	for n in 20:
		run=Run.new(3,0,true,false,100+n)
		run.stage=3
		run.choose(0)
		run.position_inside=run.room.loot
		run.interact()
		run.choose(0)
		if run.phase=="fork":
			run.choose(run.options.find("road"))
		var b := run.battle
		if not b.field.gate.has_area():
			continue
		var middle := b.field.gate.get_center()
		check(not b.field.free_at(middle),"水闸未开")
		b.hero.pos=b.machine
		b.use_machine()
		check(b.field.free_at(middle),"开闸后道路可走")
		b.hero.pos=middle
		round_trip(run)
		return
	check(false,"找不到水闸")

func _initialize() -> void:
	file=FileAccess.create_temp(FileAccess.READ_WRITE,"chapter","tmp")
	path=file.get_path_absolute()+".json"
	for id in 5:
		for n in 14:
			play(id,n)
	check(orders.size()==6,"电站顺序 "+str(orders))
	check(seen.size()==18,"室内覆盖 "+str(seen.keys()))
	loss()
	invalid_state()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	print("Chapters: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)


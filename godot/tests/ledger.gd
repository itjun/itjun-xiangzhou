extends "res://tests/fieldplay.gd"

const Targets := preload("res://tests/targets.gd")
const APPLE := ["跳火","雷步","轻鞋"]
const TRAIN := ["碎晶","厚衣","冰径","雪垒","轻鞋"]

func record(run: Run) -> void:
	var k := run.kit
	var row: Dictionary=run.history[-1]
	check(row.hp==k.hp and row.maximum==k.maximum(),"账本包含补给和厚衣的生命变化")
	if row.path=="house" or run.story==4 and run.history.size()==7:
		check(row.damage==0 and row.seconds==0,"室内整备不计算秒伤")
	else:
		check(row.damage>=4000 and row.seconds>0 and row.seconds<120,"实战用时和实际伤害入账")
	var single := Targets.measure(k,1)
	var five := Targets.measure(k,5)
	print("%d  %s  %s  %d/%d 血  %s  熟练 %d  %.1f / %.1f DPS"%
		[run.history.size(),row.path,"、".join(row.cards),k.hp,k.maximum(),k.pocket,k.mastery,single,five])
	if run.stage==Plan.LENGTH[run.story]:
		check(k.speed()==(356 if run.story==0 else 315),"轻鞋移速")
		check(k.maximum()==(112 if run.story==0 else 152),"厚衣生命")
		check(k.shield==0 and k.pocket=="糯米饭","进首领房前不抬血，不送盾，糯米饭还在")
		check(k.relics.size()==(1 if run.story==0 else 3),"三格遗物")
		check(absf(single/(150 if run.story==0 else 170)-1)<0.08,"单体输出")
		check(absf(five/(370 if run.story==0 else 430)-1)<0.08,"五怪合计输出")
		print("首领前  ",k.snapshot(),"  站序 ",run.lights)

func choose_card(run: Run) -> bool:
	var train := run.story==4
	var card := ""
	match run.rewards[0]:
		"survive": card="厚衣"
		"elite": card="布腰带" if run.stage==2 else "旧车票"
		"basic": card=(TRAIN if train else APPLE)[run.stage-1]
		"forge": card="扩散" if train else "集中"
		"gift": card="碎冰哨" if train else "旧铜线"
	if card not in run.options:
		print("第 ",run.stage," 关重抽 ",run.rewards[0])
		run.reroll()
	if card not in run.options:
		return false
	run.choose(run.options.find(card))
	return true

func example(id: int, number: int) -> void:
	var train := id==4
	var run := Run.new(id,1 if train else 0,true,false,number)
	var items := ["竹护板","","苹果","","糯米饭","苹果"] if train else ["糯米饭","苹果","",""]
	var last := 0
	print(Plan.Stories.TITLES[id],"  ",number,"  ",Kit.WEAPONS[run.kit.weapon])
	for step in 100:
		if run.stage>last+1:
			last=run.stage-1
			record(run)
		match run.phase:
			"intro","boss","house": run.choose(0)
			"station": run.choose(0)
			"draft":
				if not choose_card(run):
					check(false,"无法按示例领卡 "+str(run.options))
					return
			"fork":
				var route := "elite" if train and run.stage<6 else ("road" if train else ("tower" if run.stage==2 else "house"))
				if not route in run.options:
					check(false,"找不到目标路线 "+route)
					return
				run.choose(run.options.find(route))
			"inside":
				if not walk(run,run.room.loot):
					check(false,"找不到剧情屋物品")
					return
			"fight":
				var b := run.battle
				if not b.is_cleared:
					course=Vector2.ZERO
					for frame in 60*240:
						if frame%6==0:
							course=decide(b)
							if run.kit.pocket=="竹护板":
								b.use_item()
							elif b.plan.is_boss and run.kit.pocket=="糯米饭" and run.kit.hp<=run.kit.maximum()-25 and b.has_targets():
								b.use_item()
								if b.meal>0:
									course=Vector2.ZERO
						run.update(DT,course,true,false)
						b.sounds.clear()
						if b.is_cleared or run.phase!="fight":
							break
					print("第 ",run.stage," 关战斗 ",snappedf(b.time,0.1)," 秒，击败 ",b.kills,"，",run.kit.hp," 血")
					if not b.is_cleared or b.is_failed:
						check(false,"示例战斗失利 "+b.plan.tag)
						return
				elif not b.is_box_open and items[run.stage-1]!="":
					if b.field.chest==Vector2.ZERO or not walk(run,b.field.chest):
						check(false,"无法开箱")
						return
				elif b.field.goal!=Vector2.ZERO:
					if not walk(run,b.field.goal):
						check(false,"无法完成目标")
						return
				else:
					run.exit_field()
			"box":
				var choice: String=items[run.stage-1]
				if choice not in run.options:
					check(false,"缺少 "+choice)
					return
				run.choose(run.options.find(choice))
			"won":
				check(run.kit.mastery==Plan.LAST_DRAFT[id],"熟练度")
				check(run.history.size()==Plan.LENGTH[id] and run.history[-1].damage==Plan.BOSS_HP[id],"账本覆盖最后一战")
				check(run.kit.hp>0 and run.kills>0 and run.stage==Plan.LENGTH[id],"按完整账本打赢")
				check(run.lights==([4,5,7] if train else []),"点亮顺序")
				return
			_:
				check(false,"出现意外状态 "+run.phase)
				return
	check(false,"示例没打完")

func _initialize() -> void:
	for mode in [true,false]:
		for chapter in 5:
			var level := Plan.new(chapter,Plan.LENGTH[chapter],1022)
			level.activity="boss"
			level.is_family=mode
			check(level.leader_health()==([2600,3800,5400,7400,10000] if mode else [3500,5200,7400,10000,13500])[chapter],"首领生命曲线")
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		example(0,1022)
		example(4,14342)
	else:
		example(int(args[0]),int(args[1]))
	print("Ledger: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)


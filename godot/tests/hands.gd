extends SceneTree

# 走到任务物附近，再从玩家实际使用的按键和屏幕状态检查结果。
const Main := preload("res://game/main.gd")
const Trip := Main.Expedition
const Run := Trip.Run
const DT := 1.0/60
var trip: Trip
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		printerr(label)
		failures+=1

func _initialize() -> void:
	call_deferred("play")

func play() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE,"handson")
	var prefix := file.get_path_absolute()
	trip=Trip.new()
	trip.art=Main.Art.new()
	trip.save_path=prefix+".story"
	trip.best_path=prefix+".best"
	root.add_child(trip)
	same_roads()
	station()
	golden_bell()
	drum_rhythm()
	lantern_guard()
	orchard_turn()
	collect_parts()
	keep_skill()
	train_rewards()
	guard_family()
	serve_apples()
	cross_together()
	repair_clock()
	make_way()
	light_show()
	fit_rails()
	trip.queue_free()
	await process_frame
	for suffix in [".story",".story.chapter",".best.family"]:
		if FileAccess.file_exists(prefix+suffix):
			DirAccess.remove_absolute(prefix+suffix)
	print("Hands: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func same_roads() -> void:
	var texture: Texture2D=load("res://art/terrain/roads.png")
	var before := texture.get_image().get_size()
	var first := Run.Town.new()
	var second := Run.Town.new()
	check(before==texture.get_image().get_size(),"导航缩图不能改变所有章节共用的道路底图")
	check(first.streets==second.streets and first.obstacles==second.obstacles,"同一座镇反复打开，路旁物件和通道一致")

func start(chapter: int) -> Run:
	trip.reset()
	trip.prepare(0,chapter)
	trip.seed_text="185321"
	trip.act("start")
	if trip.screen()=="confirm":
		wait_frames(24)
		trip.act("replace")
	return trip.run

func wait_frames(count: int, axis := Vector2.ZERO) -> void:
	for i in count:
		trip.advance(DT,axis,false,false)

func press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode=code
	key.pressed=true
	trip.handle(key,Vector2.ZERO)

func station() -> void:
	var r := start(4)
	press(KEY_ENTER)
	wait_frames(240)
	press(KEY_E)
	wait_frames(210)
	if not r.card_sets.is_empty():
		press(KEY_1)
	wait_frames(40)
	var first:=r.station
	check(r.stage==2 and first==7,"从乐园先去双轮工坊")
	press(KEY_M)
	check(trip.station_legs.size()==3 and trip.station_legs[0].station==first,"地图显示三段推荐路线")
	press(KEY_M)
	for post in [4,5]:
		press(KEY_N)
		check(r.route=="road" and r.station==post,"可依次切换三处电站")
	press(KEY_N)
	check(r.route=="road" and r.station==first,"选站只循环三座电站")
	for site in r.sites:
		check(site.at.distance_to(Run.C.zone(site.station))<900,"电箱位于真实街区")
		if site.station==5:
			r.outside=site.at
	wait_frames(18)
	check(r.can_help() and r.station==5,"徒步靠近自动选择钟楼电站")
	press(KEY_E)
	check(r.lights==[5],"按 E 合闸，无问答")

func battle_at(chapter: int, stage: int, family := true) -> Run:
	var r := Run.new(chapter,0,family,185321)
	r.stage=stage
	r.begin_chapter(false)
	r.outside=r.destination()
	for frame in 40:
		r.update(DT,Vector2.ZERO,false,false)
		if r.phase=="fight":
			break
	check(r.phase=="fight","在任务区开战")
	r.battle.spawn_wave(0)
	return r

func golden_bell() -> void:
	var r := battle_at(1,5)
	var b := r.battle
	var drummer: Trip.Foe=b.enemies[0]
	b.hero.pos=b.machine
	drummer.attack_count=2
	drummer.attack_kind="beat"
	drummer.radius=171
	drummer.aim=b.machine
	check(not r.near_machine(),"预告第三拍时还不能敲钟")
	drummer.windup=0.9
	drummer.aim=b.machine+Vector2(300,0)
	check(not r.near_machine(),"红圈没盖住钟不能敲")
	drummer.aim=b.machine
	check(r.near_machine(),"红圈盖到金钟，提示可以敲")
	r.interact()
	check(drummer.stagger>0 and drummer.attack_count==3 and not r.near_machine(),"第三拍只打断一次，提示立即消失")

func drum_rhythm() -> void:
	for family in [true,false]:
		var b := battle_at(1,5,family).battle
		var z: Trip.Foe=b.enemies[0]
		z.attack_kind="beat"
		b.kit.shield=0
		for i in 3:
			b.invulnerable=0
			b.hero.pos=z.pos
			z.aim=z.pos
			z.radius=171 if i==2 else 134
			var hp := b.kit.hp
			Trip.Battle.Enemy._hit(b,z)
			var expected: int=[4,4,7][i] if family else z.power
			check(hp-b.kit.hp==expected,"鼓手第 %d 拍，亲子轻轻重，标准保留原伤害"%[i+1])

func lantern_guard() -> void:
	var r := battle_at(3,4)
	var b := r.battle
	b.hero.pos=b.machine
	r.interact()
	check(b.summary.contains("铃") and not b.is_switched and not r.flags.has("power"),"护灯战摇铃，孩子不碰电闸")
	check(b.charge_cd>0 and b.enemies[0].stagger>0,"摇铃能吓退泥怪")

func orchard_turn() -> void:
	var r := start(0)
	wait_frames(81,Vector2(1,-1).normalized())
	var door := r.outside
	wait_frames(38,Vector2.UP)
	check(r.outside.distance_to(door)<2,"果农小屋挡在果筐和玩家之间")
	trip.task_guide.update(r)
	check(trip.task_guide.target!=r.destination() and r.town.can_see(r.outside,trip.task_guide.target,Run.Town.BODY),"被挡住时只标出眼前可达的转弯处")
	press(KEY_ENTER)
	wait_frames(260)
	check(r.phase=="fight","点带路仍然绕过房屋去果筐")

func collect_parts() -> void:
	var r := start(1)
	press(KEY_ENTER)
	wait_frames(180)
	check(r.can_help() and r.stage==1,"带路后等待孩子动手")
	press(KEY_E)
	press(KEY_E)
	check(r.stage==2,"一次收齐齿轮，重复按键不跳关")

func keep_skill() -> void:
	var r := start(0)
	r.kit.grant("跳火")
	r.kit.grant("跳火")
	r.kit.grant("厚衣")
	r.tale.remember(r.kit,Run.C.world(246,479),90.0,10,0)
	var next := Run.new(1,0,true,185321,r.town)
	next.begin_chapter(true,r.tale.past)
	check(next.kit.rank("跳火")==2 and next.kit.rank("厚衣")==1,"换章保留全部本领和等级")
	check(next.card_sets.is_empty() and next.kit.relics.size()==1,"章末纪念品随剧情送出，不用选卡")
	check("跳火" in next.growth_line() and "2" in next.growth_line() and next.kit.relics[0] in next.growth_line(),"过章时看得到继承的本领、等级和纪念品")
	var saved := next.snapshot()
	var copy := Run.new(0,0,true,1,r.town)
	check(copy.restore(saved) and copy.snapshot()==saved,"核心本领和纪念品能接着用")

func train_rewards() -> void:
	var r := start(4)
	var picks := []
	for frame in 60*100:
		if r.stage==6 and r.card_sets.is_empty():
			break
		if not r.card_sets.is_empty():
			if r.stage not in picks:
				picks.append(r.stage)
				check(r.card_sets.all(func(row):return row.size()==1),"一张卡只讲一件事")
			press(KEY_1)
		elif r.is_working():
			press(KEY_1+Run.Tale.WORK[r.plan.activity].sequence[r.tale.step])
		elif r.can_ride():
			press(KEY_E)
			check(r.scene!=null and r.scene.id=="ride","按 E 上车")
		elif r.plan.is_station and r.phase=="walk":
			r.outside=r.destination()
			press(KEY_E)
		elif r.can_help():
			press(KEY_E)
		elif trip.walk_action=="":
			press(KEY_ENTER)
		trip.advance(DT,Vector2.ZERO,false,false)
	check(picks==[2,4,6],"从车站钥匙到红瓦街按星光进度选牌 "+str(picks))
	check(r.stage==6 and r.kit.mastery==3 and r.kit.upgrade!="" and r.kit.star_level==3,"前五段按星光成长，第三段保底改造")
	wait_frames(264)
	press(KEY_ENTER)
	wait_frames(638)
	check(r.stage==6 and r.can_help() and r.plan.activity=="rally","长路中间先到桥头接乡亲，不会直接开打")
	if r.phase=="walk":
		press(KEY_E)
		check(r.stage==6 and r.plan.activity=="fight" and r.card_sets.is_empty(),"举旗后接着去红瓦街，不多选一次卡")

func guard_family() -> void:
	var r := battle_at(2,3)
	var b := r.battle
	var first := b.escort
	b.enemies.clear()
	for i in 72:
		r.update(DT,Vector2.ZERO,false,false)
	check(b.escort.distance_to(first)>60 and b.field.free_at(b.escort),"每波过后祖孙往桥头走，下一处接应点能站人")

func visit(chapter: int, stage: int) -> Run:
	var r := Run.new(chapter,0,true,185321)
	r.stage=stage
	r.begin_chapter(false)
	r.outside=r.destination()
	for i in 40:
		r.update(DT,Vector2.ZERO,false,false)
	return r

func serve_apples() -> void:
	var r := visit(0,4)
	for index in [1,0,2]:
		r.answer(index)
		for i in 20:
			r.update(DT,Vector2.ZERO,false,false)
	check(r.stage==4 and not r.is_working() and r.tale.step==3,"洗完手还得亲手分苹果")
	if r.stage!=4 or r.tale.step!=3:
		return
	var waiting := r.tale.points.duplicate()
	for who in ["奶奶","弟弟"]:
		r.outside=r.destination()
		for i in 28:
			r.update(DT,Vector2.ZERO,false,false)
		check(who in r.nearby().get("text",""),"亲手给"+who+"递苹果")
		r.interact()
	check(r.stage==5,"大家分到苹果才去保护最后一筐")
	check(r.get("apple_guests")==waiting,"分完后奶奶和弟弟留在收到苹果的地方")

func cross_together() -> void:
	var r := visit(2,5)
	r.interact()
	r.outside=r.destination()
	for i in 24:
		r.update(DT,Vector2.ZERO,false,true)
	r.interact()
	check(r.tale.step==1,"桥中央不能抢跑")
	for i in 50:
		r.update(DT,Vector2.ZERO,false,false)
	r.interact()
	check(r.tale.step==2,"家人跟上了再出发")

func enter_shop(chapter: int, step: int) -> Run:
	var r := visit(chapter,step)
	r.interact()
	check(r.phase=="inside","走进主线屋")
	for frame in 34:
		r.update(DT,Vector2.ZERO,false,false)
	r.position_inside=r.room.loot
	r.interact()
	return r

func repair_clock() -> void:
	var r := enter_shop(1,4)
	check(r.is_working() and r.has_errand(6),"靠近钟表师傅后亲手安装零件")
	if not r.is_working():
		return
	for part in [2,0,1,2]:
		for frame in 22:
			r.update(DT,Vector2.ZERO,false,false)
		if part==0:
			check(r.tale.step==0 and r.kit.hp==r.kit.maximum(),"零件不合适可以换一件，不扣血")
		r.answer(part)
	check(r.flags.get("pendulum",false) and not r.is_working() and not r.has_errand(6),"齿轮、钟摆、发条都装好才启动大钟")

func make_way() -> void:
	var r := enter_shop(4,7)
	check(r.tale.step==1 and r.has_errand(17),"邀请祖孙先走，自己的票还没有盖章")
	for frame in 160:
		r.update(DT,Vector2.ZERO,false,false)
	r.interact()
	check(r.tale.step==1 and not r.flags.has("ticket"),"站着连按不会替孩子让路")
	r.position_inside=r.room.loot+Vector2(176,58)
	for frame in 260:
		r.update(DT,Vector2.ZERO,false,false)
	check(r.tale.step==2 and r.has_errand(17),"走到等候脚印，祖孙先检票")
	r.position_inside=r.room.loot
	r.interact()
	check(r.flags.get("ticket",false) and not r.has_errand(17),"最后再盖自己的章")

func light_show() -> void:
	var r := visit(3,5)
	r.tale.colors=[2,0,2]
	r.answer(0)
	for frame in 115:
		r.update(DT,Vector2.RIGHT,false,false)
	check(r.phase=="walk" and r.flags.get("power",false) and r.is_showing(),"举旗后先看自己点亮的摩天轮，不能抢先开战")
	if not r.is_showing():
		return
	var foot := r.outside
	r.update(DT,Vector2.RIGHT,false,false)
	check(r.outside==foot,"演出中不会被走路键拖走")
	r.skip_scene()
	for frame in 60:
		r.update(DT,Vector2.ZERO,false,false)
	check(r.phase=="fight" and not r.is_showing(),"主动跳过后原地开始捣蛋鬼战")

func fit_rails() -> void:
	var r := visit(2,4)
	for part in [0,1,0]:
		r.answer(part)
		for frame in 20:
			r.update(DT,Vector2.ZERO,false,false)
		if part==1:
			check(r.tale.step==1 and r.stage==4,"三格板装在桥的上边")
	check(r.stage==5 and r.is_showing() and r.scene.id=="rails","亲手装好两段护栏后先看看桥再出发")
	var row: Array=Run.C.BRIDGES[r.plan.bridge]
	var end := Run.C.world(row[0]-row[2]*0.5,row[1])
	var planks := r.town.visible(end-Vector2(250,300),Vector2(860,650))
	for i in 2:
		check(planks.filter(func(p):return p.get("repair_row")==i).size()==3-i,"桥上实际缺口与长短板一致")

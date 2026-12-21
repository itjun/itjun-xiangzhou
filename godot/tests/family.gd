extends "res://tests/fieldplay.gd"

# 主线全程和支线实战用正常操作。另有独立的失手、坏档和路线边界用例。
const Main := preload("res://game/main.gd")
const Trip := Main.Expedition
const Tale := Trip.Run.Tale
const C := Trip.Run.C
var trip: Trip
var prefix := ""
var captures := ""
var seen := {}
var images := {}
var is_movement_only := false
var is_balance := false
var is_exploring := false
var is_standard := false
var desired_weapon := 0

func picture(label: String) -> void:
	if captures=="" or images.has(label):
		return
	images[label]=true
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(captures.path_join(label+".jpg"),0.95)==OK,"截图 "+label)

func sample() -> void:
	var r := trip.run
	if r.phase=="won":
		return
	var key := "%d-%d-%s-%s-%d"%[r.story+1,r.stage,r.plan.activity,r.phase,r.tale.step]
	if r.is_working():
		key+="-play"
	if not r.card_sets.is_empty():
		key+="-pick"
	if r.is_showing():
		key="scene-%s-%d"%[r.scene.id,int(3.0*r.scene.age/r.scene.shot.seconds)]
	elif r.phase=="inside" and not r.has_errand(r.room_id):
		key+="-done"
	elif r.can_help() or r.has_story_job() and r.can_interact_inside():
		key+="-near"
	if not seen.has(key):
		seen[key]=true
		var copy := Trip.Run.new(0,0,true,1,r.town)
		var data := r.snapshot()
		var ok := copy.restore(data.duplicate(true))
		check(ok and copy.snapshot()==data,"断点恢复 "+key)
		if r.is_showing():
			var invalid := data.duplicate(true)
			invalid.street.scene.age=NAN
			check(not copy.restore(invalid),"拒绝损坏的过场进度 "+key)
	if captures!="":
		if r.is_showing():
			if fposmod(3.0*r.scene.age/r.scene.shot.seconds,1.0)>0.47:
				await picture(key)
			return
		if r.phase=="fight" and r.battle.combat_seconds<2.2 and not r.battle.is_cleared:
			return
		if r.phase=="arrival" and r.scene_time>2.5 or not r.card_sets.is_empty() and r.scene_time>2.4:
			return
		if r.is_working() and r.door_time>0.04 or r.can_help() and r.is_following:
			return
		if r.phase=="walk" and r.card_sets.is_empty() and not r.is_working() and Trip.Field.area_distance(r.outside,r.destination())>470:
			return
		await picture(key)

func _initialize() -> void:
	call_deferred("play")

func start(id: int, hero: int, number: int, is_series: bool) -> void:
	trip.reset()
	trip.prepare(hero,id,is_series)
	trip.seed_text=str(number)
	trip.is_family=not is_standard
	trip.act("start")
	if trip.screen()=="confirm":
		for frame in 20:
			trip.advance(DT,Vector2.ZERO,false,false)
		trip.act("replace")

func play() -> void:
	is_movement_only=OS.get_cmdline_user_args().has("--movement-only")
	is_balance=OS.get_cmdline_user_args().has("--balance") or OS.get_cmdline_user_args().has("--standard")
	if not is_movement_only and not is_balance and not OS.get_cmdline_user_args().is_empty():
		captures=OS.get_cmdline_user_args()[0]
	var file := FileAccess.create_temp(FileAccess.READ_WRITE,"family_route")
	prefix=file.get_path_absolute()
	trip=Trip.new()
	trip.art=Main.Art.new()
	trip.save_path=prefix+".story"
	trip.best_path=prefix+".best"
	root.add_child(trip)
	if is_balance:
		var number := 1022
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--number="):
				number=arg.get_slice("=",1).to_int()
		for standard in ([true] if OS.get_cmdline_user_args().has("--standard") else [true,false]):
			is_standard=standard
			for explore in [false,true]:
				is_exploring=explore
				for weapon in 8:
					desired_weapon=weapon
					start(0,weapon/2,number,true)
					trip.hide()
					await follow_family([],true)
	elif is_movement_only:
		for number in [1022,314159,852]:
			for hero in 4:
				start(0,hero,number,true)
				await follow_family([4,5,7],true)
	else:
		await route_tests()
	trip.queue_free()
	await process_frame
	await process_frame
	for suffix in [".story",".story.chapter",".best.family",".best.standard"]:
		if FileAccess.file_exists(prefix+suffix):
			DirAccess.remove_absolute(prefix+suffix)
	print("Family: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func route_tests() -> void:
	start(0,0,1022,true)
	var orchard_start := trip.run.outside
	trip.act("map")
	await picture("map")
	trip.act("zone/11")
	check(trip.walk_action=="" and not trip.run.notice.is_empty(),"不能用全图从果园直奔车站")
	if trip.screen()=="map":
		trip.act("back")
	check(trip.run.town.path(orchard_start,Trip.Run.C.door(17)).is_empty(),"自己走也不能穿过本章边界")
	check(not trip.run.town.path(orchard_start,Trip.Run.C.door(0)).is_empty(),"当前区域能回果农小屋")
	await orchard()
	if failures==0:
		await share_apples()
	if failures==0:
		await at_the_manor()
	if failures==0:
		independent_chapter()
	if failures==0:
		await follow_family()
	if failures==0:
		restart_chapter()
		all_roads()
		start(0,0,1022,false)
		await detour()
	if failures==0:
		await variants()
		early_visit()
		optional_visit()

func orchard() -> void:
	var axis := Vector2.ZERO
	var is_checked := false
	var follows := 0
	for frame in 60*65:
		var r := trip.run
		await sample()
		if not is_checked and r.stage==2 and r.can_help():
			var goal := r.destination()
			trip.act("home")
			if not trip.resume_saved() or not trip.run.tale:
				check(false,"打扫一半，重开仍在原处")
				return
			check(trip.run.destination()==goal and trip.run.can_help(),"续玩时废纸的位置没变")
			is_checked=true
			continue
		if r.stage==3:
			break
		if r.phase=="walk":
			if not r.card_sets.is_empty():
				trip.act("pick0")
			elif r.can_help():
				trip.act("interact")
			elif trip.walk_action=="":
				if r.stage==2:
					follows+=1
				trip.act("follow")
		elif r.phase=="fight":
			if r.stage==2:
				break
			if r.battle.is_cleared:
				axis=Vector2.ZERO
				if trip.walk_action=="":
					trip.act("follow")
			elif frame%9==0:
				axis=decide(r.battle)
		trip.advance(DT,axis if r.phase=="fight" else Vector2.ZERO,false,false)
	check(trip.run.stage==3 and trip.run.history[1].seconds==0,"亲手清洁果园，不强制守塔或打第二场")
	check(is_checked,"拾取前可续玩")
	check(follows<=1,"带路在每张纸旁停下，等待孩子动手 "+str(follows))

func independent_chapter() -> void:
	var state := trip.run.snapshot()
	trip.home()
	trip.prepare(2,3,false)
	trip.act("start")
	check(trip.screen()=="walk","新开一个单章不会要求替换主线进度")
	if failures:
		return
	var other := trip.run.snapshot()
	trip.home()
	check(trip.resume_saved() and trip.run.snapshot()==state,"单章结束后，主线留在原地")
	trip.home()
	check(trip.resume_saved(true) and trip.run.snapshot()==other,"独立续玩单章")
	trip.home()
	check(trip.resume_saved() and trip.run.snapshot()==state,"主线和单章可以交替续玩")

func travel_until_game() -> void:
	for i in 60*28:
		var r := trip.run
		await sample()
		if r.tale.is_playing or r.phase in ["fight","lost","won"]:
			return
		if r.is_showing():
			trip.advance(DT,Vector2.ZERO,false,false)
			continue
		if r.phase in ["house","swap"] or not r.card_sets.is_empty():
			trip.act("pick0")
		elif r.can_help() or r.has_story_job() and r.can_interact_inside():
			trip.act("interact")
		elif trip.walk_action=="":
			trip.act("follow")
		trip.advance(DT,Vector2.ZERO,false,false)

func act_and_wait(id: String) -> void:
	trip.act(id)
	for i in 34:
		trip.advance(DT,Vector2.ZERO,false,false)

func share_apples() -> void:
	await travel_until_game()
	var r := trip.run
	check(r.stage==4 and r.tale.is_playing and r.phase=="walk","借车后在水池边和家人洗手")
	if failures:
		return
	var hp := r.kit.hp
	act_and_wait("answer0")
	check(r.tale.step==0 and r.kit.hp==hp and r.notice!="","洗手次序选错会得到提示，不会受罚")
	for id in ["answer1","answer0","answer2"]:
		act_and_wait(id)
		await sample()
	check(r.stage==4 and r.tale.step==3 and not r.is_working(),"洗手后还得亲自把苹果分出去")
	for i in 2:
		trip.act("follow")
		for frame in 190:
			trip.advance(DT,Vector2.ZERO,false,false)
			if r.can_help():
				break
		await sample()
		check(r.can_help() and r.tale.step==3+i,"把苹果交给第 %d 位家人"%(i+1))
		act_and_wait("interact")
	check(r.stage==5 and r.phase=="walk" and r.history[3].seconds==0,"打湿、搓洗、冲净后才分苹果")

func at_the_manor() -> void:
	await travel_until_game()
	var r := trip.run
	check(r.phase=="fight" and r.plan.is_boss,"分好苹果后才遇到贪吃怪")
	if failures:
		return
	var axis := Vector2.ZERO
	for frame in 60*70:
		await sample()
		if r.phase!="fight":
			break
		if frame%9==0:
			axis=decide(r.battle)
		trip.advance(DT,axis,false,false)
	var foot := r.focus()
	check(r.is_showing(),"果车掉出齿轮，原地交给下一章")
	trip.act("skip")
	check(r.is_showing(),"连续按键不会误跳过开头")
	trip.act("pause")
	for i in 27:
		trip.advance(DT,Vector2.ZERO,false,false)
	check(r.is_showing() and r.scene.age==0,"暂停时镜头停止")
	trip.act("back")
	for frame in 460:
		trip.advance(DT,Vector2.ZERO,false,false)
		await sample()
	r=trip.run
	check(r.story==1 and r.stage==1 and r.phase=="walk" and r.outside.distance_to(foot)<1,"在原地接到钟楼任务，不返回菜单")
	if failures:
		return
	check(r.card_sets.is_empty() and r.kit.ranks.values().reduce(func(a,b):return a+b,0)>=3 and r.kit.relics.size()==1,"过章保留核心本领和纪念品，不再选奖励")
	trip.home()
	check(trip.resume_saved() and trip.run.story==1 and trip.run.card_sets.is_empty(),"暂停再来，不重复发过章奖励")
	if failures:
		return
	for frame in 40:
		trip.advance(DT,Vector2.ZERO,false,false)
	check(trip.run.kit.relics.size()==1 and trip.run.card_sets.is_empty(),"首领奖励能在下一章生效")

func movement_only(b: Battle) -> Vector2:
	var pt := b.hero.pos
	var z: Foe=b.nearest(pt,1900,[],false)
	if not z:
		return Vector2.ZERO
	var d := Field.area_distance(pt,z.pos)
	var toward := ((z.pos-pt)/Field.PLANE).normalized()
	if d>295 or not b.field.can_see(pt,z.pos):
		return _toward(b,z.pos)
	if d<138:
		return -toward
	if z.is_guarded or z.windup>0:
		return toward.orthogonal()
	return Vector2.ZERO

func follow_family(order := [4,5,7], is_fresh := false) -> void:
	var who := trip.run.kit.hero_id%2
	var colors := [2,2,0] if who==1 else [0,1,2]
	var fights := []
	var bridges := 0
	var axis := Vector2.ZERO
	var is_combat := false
	var clock_times := []
	var bosses := []
	var pack_times := []
	var changed := -1
	var last_run := trip.run
	var selected := -1
	var next_move := 0.0
	var picks := {}
	var scenes := {}
	for frame in 60*1250:
		var r := trip.run
		if not is_fresh:
			await sample()
		if last_run!=r:
			clock_times.append(snappedf(last_run.elapsed,0.1))
			check(last_run.focus().distance_to(r.outside)<1 and last_run.town==r.town,"原地交接到 "+Tale.TITLES[r.story])
			last_run=r
		if is_balance and desired_weapon%2==1 and r.kit.unlocked_weapons.size()==2 and r.kit.weapon!=desired_weapon:
			var event := InputEventKey.new()
			event.keycode=KEY_TAB
			event.pressed=true
			trip.handle(event,Vector2.ZERO)
		if r.phase=="arrival" and changed!=r.story:
			changed=r.story
			bosses.append(snappedf(r.battle.combat_seconds,0.1))
		if r.phase=="won" or r.phase=="lost" or trip.overlay!="":
			break
		if r.phase=="fight" and not is_combat:
			next_move=0.0
			axis=Vector2.ZERO
			if r.camp<0:
				fights.append([r.story,r.stage])
			check(r.focus().distance_to(r.outside)<1,"原地开战 "+str(r.stage))
		is_combat=r.phase=="fight"
		var direction := Vector2.ZERO
		if r.is_showing():
			scenes[r.scene.id]=true
		elif r.is_working():
			var choices := {"wash":[1,0,2],"chime":[0,1,0],"clock":[0,1,2],"care":[who],"rail":[1,0],"wheel":[1],"paint":colors,"park":[0],"wind":[1],"bell":[0,1,0],"water":[1],"power":[0]}
			if not choices.has(r.work_kind()):
				check(false,"未知的互动 "+r.work_kind())
				break
			trip.act("answer"+str(choices[r.work_kind()][r.tale.step]))
		elif r.phase in ["house","swap"] or not r.card_sets.is_empty():
			if not r.card_sets.is_empty():
				picks[Vector2i(r.story,r.stage)]=true
			trip.act("pick"+str(who) if r.phase=="house" else "pick0")
		elif is_exploring and r.phase=="walk" and r.stage==2 and r.story<=1 and not r.is_following and trip.walk_action=="" and "tower"+str(2*r.story) not in r.treasures:
			var tower: Dictionary=r.camps[2*r.story]
			var box := r.growth_boxes().filter(func(item):return item.id==tower.id)
			if r.nearby().get("id") in ["tower","treasure"]:
				trip.act("interact")
			else:
				trip._goto(tower.at if box.is_empty() else box[0].at)
		elif is_balance and r.can_ride():
			trip.act("interact")
		elif r.is_making_way():
			direction=(r.inside_goal()-r.position_inside).normalized()
		elif r.can_help() or r.has_story_job() and r.can_interact_inside():
			trip.act("interact")
		elif r.plan.is_station and r.phase=="walk" and selected!=r.stage:
			selected=r.stage
			if is_balance:
				order.append(r.station)
			select_station(order[r.stage-2])
		elif r.phase in ["walk","inside"] and trip.walk_action=="":
			trip.act("follow")
		elif is_combat:
			if r.battle.is_cleared:
				axis=Vector2.ZERO
				if trip.walk_action=="":
					trip.act("follow")
			elif is_movement_only and frame%9==0 and r.battle.time>=next_move:
				axis=movement_only(r.battle)
				next_move=r.battle.time+0.36
			elif not is_movement_only and frame%9==0:
				axis=decide(r.battle)
		if r.story==2 and r.stage==5 and r.plan.is_crossing and r.tale.step==1:
			if bridges==0:
				check(r.world_speed(true)<=500,"等一等奶奶，带路和快跑过桥都会慢下来")
			bridges+=1
		var pack: Battle=r.battle if is_balance and r.camp>=0 and r.camps[r.camp].kind=="pack" else null
		trip.advance(DT,axis if is_combat else direction,false,false)
		if pack and r.camp<0 and pack.is_cleared:
			pack_times.append(snappedf(pack.combat_seconds,0.1))
	var end := trip.run
	clock_times.append(snappedf(end.elapsed,0.1))
	if is_balance:
		check("ride" in scenes,"三站后搭车返程")
		print("DATA ",JSON.stringify({"number":end.seed_value,"standard":is_standard,"explore":is_exploring,"weapon":desired_weapon,"level":end.kit.star_level,"chapters":clock_times,"bosses":bosses,"packs":pack_times,"lights":end.lights,"won":end.phase=="won","ride":"ride" in scenes,"boxes":end.treasures,"stage":end.stage,"story":end.story,"phase":end.phase}))
		print("街面耗时 ",pack_times)
		print("实战 ",is_standard," 探索 ",is_exploring," ",Kit.WEAPONS[desired_weapon]," 星光等级 ",end.kit.star_level," 成长箱 ",end.treasures)
		check(end.kit.weapon==desired_weapon and bosses.size()==5 and bosses[-1]>=25 and bosses[-1]<=65,"双武器末战 25 至 65 秒")
		check(not is_exploring or end.treasures.size()>=2,"守两塔开两箱")
	print(C.HEROES[end.kit.hero_id].name," ",end.seed_value," ",end.lights," 章时 ",clock_times," 首领 ",bosses)
	if is_movement_only:
		check(bosses.size()==5 and bosses.max()<=65,"仅走位也能在 65 秒内打完每场首领战")
	trip.show()
	trip.queue_redraw()
	await picture("reunion")
	check(end.story==4 and end.phase=="won","走到电车结局，停在 %d/%d %s %s"%[end.story,end.stage,trip.screen(),end.plan.task()])
	check(end.kit.star_level>=10 and end.kit.mastery==10 and picks.size()>=8,"五章累计升级 "+str(picks))
	check(scenes.size()==Trip.Run.Interlude.SHOTS.size()-int(not is_fresh)-int(not is_balance),"完整观看五章过场 "+str(scenes.keys()))
	check(bridges>0 and end.lights==order and end.flags.get("ticket",false),"扶过桥、送电、核票")
	var expected := [[1,3],[1,5],[2,3],[2,6],[3,4],[3,6],[4,6],[4,8]]
	if is_fresh:
		expected=[[0,1],[0,5]]+expected
	check(fights==expected,"各章只打一场剧情战和首领 "+str(fights))
	check(end.tale.past.size()==4,"完整保留前四章的纪念")
	if end.tale.past.size()==4:
		check(end.tale.past[3].get("colors")==colors and end.tale.past[2].get("companion")==who,"把配色和陪过桥的家人带到团圆饭")
		var recap := Trip.Run.new(4,end.kit.hero_id,true,end.seed_value,end.town)
		recap.begin_chapter(true,end.tale.past)
		var wrong := recap.snapshot()
		wrong.tale.past[3].colors=[-1,7,100]
		var decoder := Trip.Run.new(0,0,true,1,end.town)
		check(not decoder.restore(wrong),"不读无法挂上的星灯")
		wrong=recap.snapshot()
		wrong.tale.past[2].erase("companion")
		check(not decoder.restore(wrong),"不读缺少过桥分工的记录")

func select_station(which: int) -> void:
	var r := trip.run
	for i in r.sites.size():
		if r.sites[i].route=="road" and r.sites[i].station==which:
			trip.act("map")
			trip.act("target/"+str(i))
			check(r.station==which and trip.walk_action=="site","全图选电站 "+str(which))
			return
	check(false,"缺少电站 "+str(which))

func variants() -> void:
	var orders := [[4,7,5],[5,4,7],[5,7,4],[7,4,5],[7,5,4]]
	for i in orders.size():
		var hero := (i+1)%4
		if i>=3:
			# 后两次从末班车篇出发，只看另外两种通电次序。
			start(4,hero,1023+i,false)
			for frame in 60*260:
				var r := trip.run
				if r.stage>=5:
					break
				if r.phase=="fight":
					trip.advance(DT,decide(r.battle),false,false)
					continue
				if r.is_working():
					trip.act("answer"+str(Tale.WORK[r.plan.activity].sequence[r.tale.step]))
				elif not r.card_sets.is_empty():
					trip.act("pick0")
				elif r.can_help():
					trip.act("interact")
				elif trip.walk_action=="":
					if r.stage>1:
						select_station(orders[i][r.stage-2])
					else:
						trip.act("follow")
				trip.advance(DT,Vector2.ZERO,false,false)
			check(trip.run.lights==orders[i],"单章自选顺序 "+str(orders[i]))
		else:
			start(0,hero,1023+i,true)
			await follow_family(orders[i],true)

func early_visit() -> void:
	for id in [0,1,4]:
		start(id,1,1022,false)
		var r := trip.run
		var room: int={0:1,1:6,4:17}[id]
		trip.act("map")
		trip.act("visit/"+str(room))
		for i in 60*100:
			if r.phase=="inside" and not r.has_errand(room):
				break
			var axis:=Vector2.ZERO
			if not r.card_sets.is_empty() or r.phase=="swap":
				trip.act("pick0")
			elif r.phase=="fight":
				axis=decide(r.battle)
			elif r.phase=="walk" and trip.walk_action=="":
				trip.act("visit/"+str(room))
			elif r.phase=="inside" and trip.walk_action=="":
				trip.act("follow")
			trip.advance(DT,axis,false,false)
		check(r.phase=="inside" and room in r.visited,"先到"+C.HOUSES[room][0]+"可以打听消息")
		check(not r.flags.has("lane") and not r.flags.has("pendulum") and not r.flags.has("ticket"),"提前进屋不能代办后面的任务")
		if r.phase!="inside":
			continue
		var resumed := Trip.Run.new(0,0,true,1,r.town)
		check(resumed.restore(r.snapshot()),"预先拜访时可以保存")
		# 模拟后来正式轮到这栋屋，之前来打听过也要办理主线手续。
		resumed.stage={0:3,1:4,4:7}[id]
		resumed._start_stage()
		check(resumed.has_errand(room),"正式到站还有事可做 "+str(room))

func optional_visit() -> void:
	start(0,0,1022,false)
	var r := trip.run
	r.stage=2
	r._start_stage()
	var side: Dictionary=r.camps[0]
	r.outside=side.at
	for i in 60:
		r.update(DT,Vector2.ZERO,false,false)
	check(r.phase=="walk" and r.stop==0,"路过哨塔仍然去捡纸")
	r.interact()
	r.update(DT,Vector2.ZERO,false,false)
	check(r.phase=="fight" and r.plan.is_tower,"按 E 直接守塔")

func restart_chapter() -> void:
	var previous := trip.run.tale.past.slice(0,1)
	trip.reset()
	trip.prepare(0,1,true)
	trip.story=1
	trip.is_family=false
	trip.seed_text="1022"
	trip.run=Trip.Run.new(1,0,false,1022)
	trip.run.begin_chapter(true,previous)
	trip._switch("")
	# 从第二章真实过章记录建一个标准模式断点。
	for frame in 60*70:
		var r := trip.run
		if r.phase=="fight":
			break
		if r.is_working():
			trip.act("answer"+str([0,1,0][r.tale.step]))
		elif not r.card_sets.is_empty():
			trip.act("pick0")
		elif r.can_help():
			trip.act("interact")
		elif trip.walk_action=="":
			trip.act("follow")
		trip.advance(DT,Vector2.ZERO,false,false)
	if trip.run.phase!="fight":
		check(false,"标准模式走到风车旁")
		return
	trip.run.battle.hurt(1000,Vector2.ZERO)
	for i in 26:
		trip.advance(DT,Vector2.ZERO,false,false)
	check(trip.screen()=="lost","模拟一次标准模式失手")
	trip.act("retry")
	check(trip.run.story==1 and trip.run.stage==1 and trip.run.tale.past==previous,"标准模式直接重试本章，保留前章纪念")
	trip.home()
	check(trip.resume_saved() and trip.run.story==1 and trip.run.tale.past==previous,"标准模式退出再开能续玩本章")

func all_roads() -> void:
	var map := trip.run.town
	var available := []
	var districts := []
	for id in 5:
		var run := Trip.Run.new(id,0,true,1022,map)
		run.begin_chapter(false)
		for house in C.HOUSES.size():
			var at := C.door(house)
			if Tale.region(id).has_point(at) and not map.path(run.outside,at).is_empty():
				if house not in available:
					available.append(house)
				check(Tale.region(id).has_point(map.back_doors[house]),"侧门留在本章范围内 "+str(house))
		for zone in C.ZONES.size():
			if Tale.region(id).has_point(C.zone(zone)) and not map.path(run.outside,C.zone(zone)).is_empty() and zone not in districts:
				districts.append(zone)
	check(available.size()==18,"十八栋屋子都能到 "+str(available))
	check(districts.size()==12,"十二个区域都能走到 "+str(districts))
	var bridges := []
	for number in range(1017,1029):
		var tale := Tale.new()
		var bridge := Plan.new(2,3,number).bridge
		if bridge not in bridges:
			bridges.append(bridge)
		var before := C.orchard_start()
		for id in 5:
			Tale.bounds_for(map,Tale.region(id))
			var lights := []
			for stage in range(1,Plan.LENGTH[id]+1):
				var options := tale.sites(map,id,stage,number,lights,{"lane":number%2},0)
				for site in options:
					var label := "%d 第%d章%d段 %s"%[number,id+1,stage,site.name]
					check(Tale.region(id).has_point(site.at) and not map.path(before,site.at).is_empty(),"通路 "+label)
					if site.action=="wheel":
						check(site.at.distance_to(C.zone(7))<500,"水车任务在双轮工坊的水渠边")
					if site.action=="cross":
						check(site.bridge==bridge,"走本局的桥")
					tale.prepare(map,site)
					if tale.points.size()>1:
						var last := before
						for p in tale.points:
							check(Tale.region(id).has_point(p) and last.distance_to(p)>102 and not map.path(last,p).is_empty(),"收集点分开可达 "+label)
							last=p
				var chosen: Dictionary=options.front()
				if chosen.station>=0:
					lights.append(chosen.station)
				before=chosen.at
	check(bridges.size()==4,"四桥都有出场")

func detour() -> void:
	var r := trip.run
	var axis := Vector2.ZERO
	for frame in 60*90:
		await sample()
		if r.stage==2 and r.card_sets.is_empty() and r.phase=="walk" and "tower0" not in r.cleared:
			r.outside=r.camps[0].at
			r.interact()
		if r.stage>2 or "tower0" in r.cleared:
			break
		if r.phase=="walk":
			if not r.card_sets.is_empty():
				trip.act("pick0")
			elif trip.walk_action=="":
				trip.act("follow")
		elif r.phase=="fight":
			if r.battle.is_cleared:
				axis=Vector2.ZERO
				if trip.walk_action=="":
					trip.act("follow")
			elif frame%9==0:
				axis=decide(r.battle)
		trip.advance(DT,axis if r.phase=="fight" else Vector2.ZERO,false,false)
	check(r.stage==2 and r.plan.activity=="paper" and "tower0" in r.cleared,"守塔成功后还要打扫果园")
	check("tower0" in r.cleared and r.sites.size()==1,"一次额外奖励，不能反复守同一座塔")
	var copy := Trip.Run.new(0,0,true,1,r.town)
	check(copy.restore(r.snapshot()) and copy.card_sets==r.card_sets,"守塔后重开也能领奖")
	var damaged := r.snapshot()
	damaged.history[0].site.erase("action")
	check(not copy.restore(damaged),"缺少街上交接内容的存档不读")
	damaged=r.snapshot()
	damaged.street.cleared.append("tower999")
	check(not copy.restore(damaged),"拒绝跑到镇子外面的挑战记录")

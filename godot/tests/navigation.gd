extends SceneTree

# 只根据玩家能看到的下一处路标行走。检测路线是否会隔墙、回头或在路口兜圈。
const C := preload("res://game/catalog.gd")
const Town := preload("res://game/town.gd")
const Journey := preload("res://game/journey.gd")
const Adventure := preload("res://game/adventure.gd")
const Guide := preload("res://game/guide.gd")
var checks := 0
var failures := 0
var town: Town
var game: Adventure
var crossings: Array[int]=[]

func check(is_ok: bool, label: String) -> bool:
	checks+=1
	if not is_ok:
		failures+=1
		printerr(label, " 当前位置 ",game.fight.hero.pos," 下一步 ",game.next_point," 路程 ",game.route_length," ",game.next_hint())
	return is_ok

func locate(p: Vector2) -> void:
	game.fight.hero.pos=p
	game.transition=0
	game.zone=C.nearest_zone(p)
	game._refresh_route(0.5)

func follow(label: String) -> bool:
	var f := game.fight
	var limit := game.route_length*1.5+300
	var distance := 0.0
	var is_reached := false
	for n in 2000:
		var p := f.hero.pos
		if p.distance_to(game.target())<36:
			is_reached=true
			break
		if distance>limit or game.is_blocked or game.guide.is_empty():
			break
		if not f.map.can_see(p,game.next_point,f.map.BODY) or p.distance_to(game.next_point)<0.1:
			break
		var step := (game.next_point-p).limit_length(33.0)
		var to := f.map.slide(p,step)
		if not to.is_equal_approx(p+step) or game.route_length+1<p.distance_to(game.target()):
			break
		for i in C.BRIDGES.size():
			var b: Array=C.BRIDGES[i]
			var center := C.world(b[0],b[1])
			if (p.x<center.x)!=(to.x<center.x) and absf(to.y-center.y)<b[3]*C.SCALE.y*0.5:
				crossings.append(i)
		distance+=step.length()
		f.hero.pos=to
		game._refresh_route(0.08)
	return check(is_reached and game.route_length<40,label+" 按精灵指引走到目标")

func bridges() -> void:
	var voice := Guide.new()
	voice.is_testing=true
	for k in C.BRIDGES.size():
		var b: Array=C.BRIDGES[k]
		for direction in [-1,1]:
			var label := "桥 %d 方向 %d"%[k,direction]
			var start := C.world(b[0]-direction*(b[2]*0.5),b[1])
			var end := C.world(b[0]+direction*(b[2]*0.5),b[1])
			game.set_goal(0)
			game.run.is_key=false
			game.key_pos=end
			locate(start)
			check(game.bridge==k and game.next_hint().contains("桥"),label+" 提前指桥")
			check((game.next_point.x-start.x)*direction>0 and game.next_hint().contains("右" if direction>0 else "左"),label+" 指向对岸")
			voice.reset(game)
			voice.stop()
			voice._navigation(game)
			check(voice.current==("bridge_right" if direction>0 else "bridge_left"),label+" 与语音同向")
			follow(label)
			locate(end)
			check(game.bridge<0 and not game.next_hint().contains("过桥"),label+" 离桥后不折返")
	voice.player.free()
	game.key_pos=Vector2.INF
	game.run.is_key=true

func errands() -> void:
	game.set_goal(7,false,true)
	locate(C.zone(0))
	var first := game.destination
	check(first==town.devices[7] and game.is_marked and not game.is_blocked,"自由选水车")
	locate(C.zone(10))
	check(game.destination==first and game.goal_id==7 and not game.is_blocked,"偏航后仍去原电站")
	follow("红瓦街绕路去水车")
	check(game.interaction().action=="switch" and game.next_hint()=="启动电箱","到达后改为操作提示")
	game.set_goal(5,false,true)
	game._refresh_route(0)
	check(game.destination==town.devices[5] and game.guide[-1]==game.destination,"换选钟楼立刻刷新")
	locate(C.door(0))
	game.interact()
	locate(game.fight.hero.pos)
	check(game.room_id==0 and game.bridge<0 and game.target_name()=="宝箱","进屋看宝箱")
	follow("果农小屋")
	game.interact()
	game.choose(0)
	game._refresh_route(0.5)
	check(game.target_name()=="正门" and game.target()==game.fight.map.front,"搜完指向出口")
	follow("回正门")
	game.interact()
	locate(game.fight.hero.pos)
	check(game.room_id==-1 and game.goal_id==5 and game.destination==town.devices[5],"出门继续原任务")
	game.set_goal(11,true,true)
	game._refresh_route(0)
	check(game.destination==C.door(11) and game.target_name()=="水车维修间","主动标记房子")
	game.run.is_key=false
	game.set_goal(0)
	game.key_pos=Vector2(-3500,-3500)
	game._refresh_route(0)
	check(game.is_blocked and game.next_hint().contains("换个目标"),"不可达时给出换目标提示")
	game.key_pos=Vector2.INF
	game.set_goal(0)
	game._refresh_route(0)
	check(not game.is_blocked and not game.guide.is_empty(),"换目标后能恢复")
	follow("果园回喷泉集市")
	game.stage=4
	game._refresh_route(0)
	check(game.guide.is_empty() and game.bridge<0 and game.route_length==0,"守电站时精灵让开")
	game.set_goal(4)
	game.is_paused_wave=true
	game._refresh_route(0)
	check(not game.guide.is_empty() and game.objective().contains("继续战斗"),"离开战场后指回电箱")

# 从果园一路按精灵给的方向走，在每座桥的中线记一次通过。原地掉头也会再记一次。
func station_orders() -> void:
	for order in [[4,5,7],[4,7,5],[5,4,7],[5,7,4],[7,4,5],[7,5,4]]:
		var run := Journey.new()
		run.growth.seed_value=38
		game=Adventure.new(town,run)
		crossings.clear()
		for target in [0]+order+[9,11]:
			game.set_goal(target,false,target in C.STATIONS)
			check(game.plan.zones[game.mission_index()]==target,"自选电站和高亮任务一致")
			if target in C.STATIONS:
				var saved_order := game.plan.train.order.duplicate()
				var tower := game.plan.towers.find_custom(func(p):return C.nearest_zone(p) in run.targets())
				if tower>=0:
					game.mark_tower(tower)
					check(game.plan.train.order==saved_order,"标记电站附近的塔不改变电站顺序")
					game.set_goal(target,false,true)
			game._refresh_route(0)
			if not follow("电站顺序 "+str(order)+" 目标 "+str(target)):
				break
			match target:
				0: run.is_key=true
				4,5,7: run.light(target)
				9: run.is_fair=true
				11: run.is_boss=true
		check(run.is_boss and crossings.size() in [2,4],"去程回程各走一座桥 "+str(order))
		for bridge in crossings:
			check(crossings.count(bridge)==1,"同一局不往返同一座桥 "+str(order)+" "+str(crossings))

func _initialize() -> void:
	town=Town.new()
	game=Adventure.new(town,Journey.new())
	bridges()
	errands()
	station_orders()
	print("Navigation: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

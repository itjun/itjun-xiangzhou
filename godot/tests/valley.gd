extends "res://tests/fieldplay.gd"

# 从按回车带路到短片前，全程使用同一个 Session 和地图。沿用实战测试的走位，
# 不按普攻，不传送过关，不改双方血量，也不跳波。
const Main := preload("res://game/main.gd")
const Walk := Main.Expedition.Run
const C := Walk.C
var trip: Main.Expedition
var town := Walk.Town.new()
var is_checked_history := false
var is_checked_cards := false
var is_checked_cache := false
var is_checked_leader := false
var branches := {}
var completed := 0
var tests_dir := ""

func _initialize() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE,"valley_route")
	tests_dir=file.get_path_absolute()
	trip=Main.Expedition.new()
	trip.art=Main.Art.new()
	trip.save_path=tests_dir+".journey"
	trip.best_path=tests_dir+".best"
	root.add_child(trip)
	for is_branch in [false,true]:
		for id in 5:
			_journey(id,[0,2,1,3,1][id],[1022,23,5124,1300,14342][id],is_branch)
	check(completed==10 and is_checked_cards and is_checked_history and is_checked_cache and is_checked_leader,"两组五篇全通并校验存档")
	check(branches.has("tower") and branches.has("elite") and branches.has("road"),"三种路线都实际走过")
	_return_to_orchard()
	_houses()
	_anchors()
	_guard_ring()
	_narrow_path()
	_boss_controls()
	_street_actions()
	_sprint()
	_station_order()
	_thrower()
	trip.queue_free()
	await process_frame
	await process_frame
	for suffix in [".journey",".best.family",".best.standard"]:
		if FileAccess.file_exists(tests_dir+suffix):
			DirAccess.remove_absolute(tests_dir+suffix)
	print("Valley: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func _begin(id: int, hero: int, number: int) -> Walk:
	trip.reset()
	trip.prepare(hero,id)
	trip.run=Walk.new(id,hero,true,number,town)
	trip.run.choose(0)
	trip._switch("")
	return trip.run

func _resume(snapshot: Dictionary) -> Walk:
	var fresh := Walk.new(0,0,true,1,town)
	return fresh if fresh.restore(snapshot) else null

func _check_save(r: Walk) -> void:
	var state := r.snapshot()
	var copy := _resume(state.duplicate(true))
	check(copy!=null,"能续玩 %d / %d %s"%[r.story,r.stage,r.phase])
	if copy:
		check(copy.focus().is_equal_approx(r.focus()) and copy.kit.hp==r.kit.hp and copy.sites==r.sites,"位置和地点保留")
		check(copy.snapshot()==state,"恢复后数据一致 "+r.phase)
	if not is_checked_history and r.history.size()>=2:
		var broken := state.duplicate(true)
		broken.history[0].erase("site")
		check(not _resume(broken),"地图不读残缺的行程")
		is_checked_history=true
	if not is_checked_cache and not r.caches.is_empty():
		var broken := state.duplicate(true)
		broken.street.caches[0].at=Vector2.INF
		check(not _resume(broken),"拒绝无效箱子坐标")
		is_checked_cache=true
	if not is_checked_cards and not r.card_sets.is_empty():
		var broken := state.duplicate(true)
		broken.street.card_sets[0]=["守望灯","守望灯"]
		check(not _resume(broken),"拒绝篡改的奖励")
		is_checked_cards=true
	if not is_checked_leader and r.phase=="fight" and r.plan.is_boss and r.battle.enemies.size()>0:
		var broken := state.duplicate(true)
		broken.battle.enemies[0].maximum=13440
		check(not _resume(broken),"不恢复旧版万血首领")
		is_checked_leader=true

func _journey(id: int, hero: int, number: int, is_branch: bool) -> void:
	var r := _begin(id,hero,number)
	var previous := ""
	var last_change := 0
	var axis := Vector2.ZERO
	for tick in 60*530:
		if r.phase=="won":
			completed+=1
			check(r.history.size()==Plan.LENGTH[id] and r.history[-1].path=="boss","完整账本 "+str(id))
			check(r.history[-1].seconds<45 and r.retries==0,"亲子模式首领战无需重试 "+str(id))
			check(r.kit.upgrade!="" and r.kit.relics.size() in [1,2,3],"第三站改造和遗物")
			if id==4:
				check(r.lights==([7,5,4] if is_branch else [4,5,7]),"三座电站顺序由路线决定")
				check(r.flags.ticket and r.flags.power and r.flags.train_key,"钥匙、亮灯、核票齐全")
			return
		if tick-last_change>60*90 or r.phase=="lost" or trip.overlay!="":
			check(false,"行程卡住 %d/%d %s %s"%[id,r.stage,r.phase,trip.walk_action])
			return
		if previous!=r.phase:
			last_change=tick
			previous=r.phase
			axis=Vector2.ZERO
			if r.phase=="fight":
				check(r.focus().is_equal_approx(r.outside),"走入战斗时角色不移动")
				branches[r.route]=true
			if r.phase=="walk" and not r.card_sets.is_empty():
				check(r.card_sets.size() in [2,3],"一次只发一排选项")
				if r.stage==4:
					for cards in r.card_sets:
						check(cards.any(func(k):return k in Kit.FORGE) and cards.any(func(k):return k in Kit.RELICS),"第三站每组包含改造与遗物")
			_check_save(r)
		elif tick%480==0:
			_check_save(r)
		match r.phase:
			"walk":
				if not r.card_sets.is_empty():
					if r.scene_time<2.4:
						trip.act("pick0")
				elif trip.walk_action=="":
					if is_branch and r.sites.size()>1:
						r.mark(r.sites.size()-1)
					trip.act("follow")
			"inside":
				if trip.walk_action=="":
					trip.act("follow")
			"house","swap":
				if trip.since>0.32:
					trip.act("pick1")
			"fight":
				if r.battle.is_cleared:
					axis=Vector2.ZERO
					if trip.walk_action=="":
						trip.act("follow")
				elif tick%9==0:
					axis=decide(r.battle)
		trip.advance(DT,axis,false,false)
	check(false,"未走到结局 "+str(id))

func _houses() -> void:
	var r := _begin(4,1,777)
	for id in C.HOUSES.size():
		trip._map_action("visit/"+str(id))
		for tick in 60*38:
			trip.advance(DT,Vector2.ZERO,false,false)
			if r.phase=="inside":
				break
		check(r.room_id==id,"从街上进 "+C.HOUSES[id][0])
		if not r.room:
			return
		trip.act("follow")
		for tick in 420:
			trip.advance(DT,Vector2.ZERO,false,false)
			if r.phase=="house" and trip.since>0.25:
				trip.act("pick0")
			if id in r.visited:
				break
		check(id in r.visited and not r.has_errand(id),"室内物品只领一次 "+str(id))
		_check_save(r)
		if r.room.chest.is_finite():
			trip._goto(r.room.chest,"inside_box")
			for tick in 420:
				trip.advance(DT,Vector2.ZERO,false,false)
				if id in r.opened:
					break
			check(id in r.opened,"室内补给可领取 "+str(id))
		var is_side := id%2==1
		trip._goto(r.room.side if is_side else r.room.front,"side" if is_side else "front")
		for tick in 500:
			trip.advance(DT,Vector2.ZERO,false,false)
			if r.phase=="walk":
				break
		check(r.phase=="walk" and r.stage==1,"从对应的门出屋，不跳过主线")
		if r.phase!="walk":
			return
	check(r.visited.size()==18 and not r.flags.get("ticket",false),"提前逛车站没有车票")
	check(not town.gates.has("garden"),"取得庭院钥匙能走近路")

func _anchors() -> void:
	var bridges := {}
	for n in [1022,14342,11,210,301,379,2221,66]:
		var east := Walk.Road.sites(town,2,3,n,[],{},0)
		var west := Walk.Road.sites(town,2,4,n,[],{},0)
		bridges[east[0].bridge]=true
		check(east[0].bridge==west[0].bridge,"同一座桥的两岸")
		for id in 5:
			for stage in range(1,Plan.LENGTH[id]+1):
				var list := Walk.Road.sites(town,id,stage,n,[],{},0)
				check(list==Walk.Road.sites(town,id,stage,n,[],{},0),"种子复现地标与分岔")
				for site in list:
					if site.room>=0:
						continue
					var p := Plan.new(id,stage,n,site.station,site.route)
					p.locate(town,site,true)
					var f := Field.new(p)
					check(f.pads.size()>=14 and f.free_at(f.start_at),"街区可战斗")
					if p.is_tower:
						var stand := f.guard_spot(f.start_at)
						check(f.in_ring(stand) and stand.distance_to(f.post)>=100 and f.free_at(stand) and not f.path(f.start_at,stand).is_empty(),"带路停在圈内可见的空地")
					for point: Vector2 in [f.post,f.chest,f.lever,f.goal]:
						if point!=Vector2.ZERO:
							check(f.free_at(point) and not f.path(f.start_at,point).is_empty() and town.free_at(point),"机关和红箱可达")
					if p.has_power_box() and p.mechanism()!="电箱":
						check(f.goal!=Vector2.ZERO and f.goal!=f.lever,"电箱与战斗机关分开")
					var positions := f.arrivals(p,0,f.start_at,6)
					check(positions.size()==6 and positions.all(func(pt):return f.free_at(pt) and not f.path(pt,f.start_at).is_empty()),"所有刷怪点连通")
	check(bridges.size()==4,"四座桥都有机会走到")

func _guard_ring() -> void:
	var site: Dictionary=Walk.Road.sites(town,0,2,1022,[],{},0)[1]
	for is_family in [true,false]:
		var p := Plan.new(0,2,1022,-1,"tower")
		p.locate(town,site,is_family)
		var b := Battle.new(p,Kit.new(0))
		var f := b.field
		var start := f.post+Vector2(0,138)
		check(f.in_ring(start) and f.free_at(start),"站在守塔圈内侧")
		b.hero.pos=start
		b.hurt(5,f.post,48)
		check(f.in_ring(b.hero.pos)==is_family and b.kit.hp==b.kit.maximum()-5,"只有亲子守塔拦下出圈击退，照常扣血")
		if is_family:
			b.is_defending=true
			b.wave=3
			b.update(0.15,Vector2.DOWN,false,false)
			check(not f.in_ring(b.hero.pos) and b.away>0,"亲子守塔可以自己离圈")
			b._waves(5)
			check(b.is_failed and not b.is_defended,"主动离圈五秒仍然失守")

func _narrow_path() -> void:
	for n in [852,99]:
		var site: Dictionary=Walk.Road.sites(town,2,6,n,[],{},0)[0]
		var p := Plan.new(2,6,n)
		p.locate(town,site,false)
		var field := Field.new(p)
		var gap := Vector2(772.9683,564.0881) if n==852 else Vector2(755.873,564.0182)
		var foe := Vector2(820,490)
		for ends in [[gap,foe],[foe,gap]]:
			var path := field.path(ends[0],ends[1])
			check(not path.is_empty(),"能从桥栏夹缝沿边绕出")
			var start: Vector2=ends[0]
			for point in path:
				check(field.can_see(start,point,Field.BODY),"绕路不会穿栏")
				start=point
			check(start==ends[1],"夹缝双向路径都能走到终点")

func _boss_controls() -> void:
	for hero in 4:
		var site: Dictionary=Walk.Road.sites(town,2,6,14342,[],{},0)[0]
		var p := Plan.new(2,6,14342)
		p.locate(town,site,true)
		var b := Battle.new(p,Kit.new(hero))
		check(b.kit.weapon==2*hero and p.leader_health()==2950,"默认武器和桥头队长血量")
		W.cast(b)
		check(b.cooldown==0 and not W.can_cast(b),"无目标不消耗大招")
		b.spawn("boss",b.field.center+Vector2(411,0))
		check(W.can_cast(b),"亲子模式普通射程内可以放大招")
		W.cast(b)
		check(not b.is_aiming and b.cooldown>0 and not b.pending_skill.is_empty(),"一次按键立即施放")

func _street_actions() -> void:
	var r := _begin(0,0,1022)
	trip.act("follow")
	for tick in 60*10:
		trip.advance(DT,Vector2.ZERO,false,true)
		if r.battle:
			break
	if not r.battle:
		check(false,"加速带路能到果园")
		return
	var b := r.battle
	check(b.field.apples.size()==3,"果园有三颗苹果")
	for i in b.field.apples.size():
		b.hero.pos=b.field.apples[i]
		b._collect_nearby()
		b._collect_nearby()
		check(r.kit.shield==2*(i+1),"苹果只给一次护盾")
		check(b.objective_done()==(i==2),"捡齐三颗苹果就能交筐")
		_check_save(r)
	r.kit.pocket="糯米饭"
	r.kit.hp-=18
	r._supply("苹果",true)
	check(r.kit.hp==r.kit.maximum()-3 and r.kit.pocket=="糯米饭","即时苹果不占口袋")
	b.spawn("walker",b.hero.pos+Vector2(24,0))
	for tick in 60*5:
		r.update(DT,Vector2.RIGHT,false,true)
		if b.fire_cd>0:
			break
	check(b.fire_cd>0 and b.cooldown==0,"按着加速键进战也自动普攻，不自动放大招")
	for is_ready in [true,false]:
		r=_begin(1,1,23)
		r.outside=r.point()
		r._begin_fight(0)
		b=r.battle
		b.cooldown=0 if is_ready else 8
		b.hero.pos=b.field.goal
		b._collect_nearby()
		b._collect_nearby()
		check(b.objective_done(),"捡到钟楼零件")
		check(b.hints.has("quick") if is_ready else b.cooldown==6,"零件只缩短一次大招冷却")
		_check_save(r)
	for is_close in [true,false]:
		b=Battle.new(r.plan,Kit.new(1))
		b.escort=b.hero.pos if is_close else b.hero.pos+Vector2(600,0)
		b.hurt(10,b.hero.pos)
		check(b.in_shelter()==is_close and b.kit.hp==b.kit.maximum()-(8 if is_close else 10),"守在同伴身边才有减伤")

func _sprint() -> void:
	var regular := 0.0
	for is_fast in [false,true]:
		var r := _begin(0,0,1022)
		trip._map_action("visit/12")
		for tick in 80:
			trip.advance(DT,Vector2.ZERO,false,is_fast)
		check(not r.is_in_transit and r.is_following and is_equal_approx(r.travel_speed,r.kit.speed()*1.85),"跨区自动带路")
		if is_fast:
			check(is_equal_approx(r.travel_speed,regular),"自动带路不超过奔跑速度")
			for tick in 30:
				trip.advance(DT,Vector2.ZERO,false,false)
			check(r.travel_speed<=regular,"松开加速键恢复原速")
		else:
			regular=r.travel_speed
		trip.advance(DT,Vector2.UP,false,false)
		check(not r.is_following and r.travel_speed==0 and trip.walk_action=="","手动行走接管带路")

func _station_order() -> void:
	var orders := 0
	for a in C.STATIONS:
		for b in C.STATIONS:
			if a==b:
				continue
			var lights := []
			var last := C.STATIONS.filter(func(id):return id!=a and id!=b)
			for station in [a,b,last[0]]:
				var stage := 2+lights.size()
				var sites := Walk.Road.sites(town,4,stage,14342,lights,{},0)
				var stops := sites.filter(func(site):return site.station==station)
				check(stops.map(func(site):return site.route).has("road"),"每站都有大路")
				check(stops.size()==(1 if stage==3 else 2),"选站之后，第 2 和 4 段可走岔路")
				check(sites.all(func(site):return site.station not in lights),"亮灯后不再出现本站")
				lights.append(station)
			orders+=1
	check(orders==6,"三站可按任意顺序接电")

# 妹妹的普攻最短，投手必须从护栏后走出来。只在乡亲身边站着也能还手。
func _thrower() -> void:
	var p := Plan.new(2,3,852)
	p.locate(town,Walk.Road.sites(town,2,3,852,[],{},0)[0],true)
	var b := Battle.new(p,Kit.new(3))
	var blind := b.field.pads.filter(func(at: Vector2):return Field.area_distance(at,b.hero.pos)<400 and not b.field.can_see(at,b.hero.pos))
	check(not blind.is_empty(),"北木桥有被遮住的投手出生点")
	if not blind.is_empty():
		var z := b.spawn("orange",blind[0])
		z.delay=0
		Battle.Enemy.update(b,z,DT)
		check(z.windup==0,"投手不能隔着桥栏起手")
	for hero in 4:
		b=Battle.new(p,Kit.new(hero))
		b.hero.pos=b.field._spot(b.field.center+Vector2(218,0),[])
		b.escort=b.hero.pos
		for tick in 60*45:
			if b.is_cleared or b.kit.hp<=0:
				break
			if tick%780==230:
				W.cast(b)
			b.update(DT,Vector2.ZERO,true,false)
			for foe in b.enemies:
				if foe.kind=="orange" and is_equal_approx(foe.windup,foe.duration) and foe.windup>0:
					check(Field.area_distance(b.hero.pos,foe.pos)<=W.reach(b) and b.field.can_see(foe.pos,b.hero.pos),"投手起手时家人能还击")
		check(b.is_cleared and b.kit.hp>0,"四人都能守在乡亲身边打完投手 "+str(hero))

func _return_to_orchard() -> void:
	for chapter in range(1,5):
		var r:=Walk.new(chapter,0,true,1022,town)
		r.begin_chapter(false)
		check(not town.path(r.outside,C.door(0)).is_empty(),"回到果园 "+str(chapter))
		r.outside=C.door(0)
		r.interact()
		check(r.room_id==0 and r.phase=="inside","果农小屋一直开放")
		if not r.room:
			continue
		r.position_inside=r.room.chest
		r.interact()
		check(0 in r.opened,"回头开红箱")
		_check_save(r)

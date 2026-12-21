extends "res://tests/seamless.gd"

func _initialize() -> void:
	var r := Trip.new(4,0,true,1022)
	r.begin_chapter(false)
	check(r.chores.size()==32,"全镇 32 处")
	for site in r.camps:
		if site.kind=="pack":
			r.cleared.append(site.id)
	for job in r.chores:
		r.outside=job.at
		check(r.town.free_at(job.at) and not r.town.path(Trip.C.door(17),job.at).is_empty(),"可达 "+str(job))
		check(r.nearby().get("index")==job.index,"可互动 "+str(job)+str(r.nearby()))
		r.interact()
		if r.busy!=job.index:
			check(false,"按键启动 "+str(job))
			continue
		r.update(0.6,Vector2.ZERO,false,false)
		resume(r)
		r.update(0.61,Vector2.ZERO,false,false)
		check(job.index in r.repaired and r.busy==-1,"完成 "+job.name)
		resume(r)
		while not r.card_sets.is_empty():
			r.choose(0)
		if job.name=="水泵":
			r.kit.hp-=10
			r.interact()
			check(r.kit.hp==r.kit.maximum(),"修好水泵能喝水")
	check(r.is_cart_moved and r.is_latch_open and not r.town.gates.has("cart") and not r.town.gates.has("latch"),"便道常开")
	check(r.repaired.size()==32 and r.kit.star_level>0,"小镇修复度")
	for bad in [{"outside":Vector2(NAN,1)},{"outside":Vector2(-100,1)},{"repaired":[32]},{"treasures":["room999"]},{"dash_left":NAN},{"pending_cards":["fake"]}]:
		var state:=r.snapshot()
		state.street.merge(bad,true)
		state.erase("check")
		state.check=hash(state)
		check(not Trip.new(0,0,true,1,r.town).restore(state),"非法字段 "+str(bad))
	for order in [[4,5,7],[4,7,5],[5,4,7],[5,7,4],[7,4,5],[7,5,4]]:
		var s:=Trip.new(4,0,true,1022,r.town)
		s.begin_chapter(false)
		for id in [-1]+order:
			check(not s.can_ride(),"点满三站前不能搭车")
			if s.stage==2:
				var early:=s.snapshot()
				early.street.scene={"id":"ride","age":1.0}
				early.erase("check")
				early.check=hash(early)
				check(not Trip.new(0,0,true,1,s.town).restore(early),"拒绝提前搭车的存档")
				var route:=s.station_route()
				check(route.size()==3 and route[0].station==s.station,"默认选择最短路线第一站")
				for i in s.sites.size():
					var manual:=s.station_route(i)
					check(manual.size()==3 and manual[0].station==s.sites[i].station,"玩家改选优先")
					check(_length(route)<=_length(manual),"自动路线不比手选更远")
			while not s.card_sets.is_empty():
				s.choose(0)
			for site in s.sites:
				if site.station==id:
					s.outside=site.at
					break
			s.door_time=0
			s.select_near_station()
			s.interact()
			resume(s)
		check(s.lights==order,"真实电站 "+str(order))
		while not s.card_sets.is_empty():
			s.choose(0)
		check(s.can_ride(),"三灯全亮后可搭车")
		var foot:=s.outside
		s.outside=Trip.C.door(0)
		check(not s.can_ride() and not s.town.path(s.outside,s.point()).is_empty(),"可继续逛镇并步行回总闸")
		s.outside=foot
		var loadout:=s.kit.snapshot()
		var departure:=s.clock()
		s.interact()
		s.update(1.0,Vector2.ZERO,false,false)
		check(s.scene!=null and s.scene.id=="ride" and s.outside==foot,"车在途中")
		resume(s)
		var loaded:=Trip.new(0,0,true,1,s.town)
		check(loaded.restore(s.snapshot()),"搭车中读档")
		loaded.update(1.51,Vector2.ZERO,false,false)
		check(loaded.outside==s.point() and loaded.stage==5 and not loaded.can_ride(),"下车只到总闸，不代替合闸")
		check(loaded.kit.snapshot()==loadout and loaded.lights==order,"乘车不改成长和灯序")
		check(is_equal_approx(loaded.clock()-departure,2.5),"续乘计时只算一次")
		resume(loaded)
		s.skip_scene()
		check(is_equal_approx(s.clock()-departure,1.0),"跳过后只计实际乘车时间")
		check(s.outside==loaded.outside and not s.can_ride(),"跳过乘车演出也只到总闸")
		resume(s)
	print("Errands: ",checks," checks, ",failures," failures")
	quit(int(failures>0))

func _length(route: Array) -> float:
	var total:=0.0
	for leg in route:
		total+=leg.length
	return total

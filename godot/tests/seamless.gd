extends "res://tests/fieldplay.gd"

const Trip := preload("res://game/expedition/valley_run.gd")

func resume(r: Trip) -> void:
	var state := r.snapshot()
	var copy := Trip.new(0,0,true,1,r.town)
	check(copy.restore(state) and copy.snapshot()==state,"原地续玩 "+str(r.camp))

func _initialize() -> void:
	var town := Trip.Town.new()
	for family in [true,false]:
		for hero in 4:
			var r := Trip.new(0,hero,family,1022,town)
			r.begin_chapter(true)
			resume(r)
			r.door_time=0
			var group := r.camps.size()-1
			r.outside=r.camps[group].at
			r.update(DT,Vector2.ZERO,false,false)
			check(r.camp==group and r.battle.hero.pos==r.outside and r.battle.field.border.is_empty(),"街面遇敌")
			if r.camp<0:
				continue
			resume(r)
			r.battle.hero.pos=town.ground(r.outside+Vector2(-1300,0))
			r.update(DT,Vector2.ZERO,false,false)
			check(r.phase=="walk" and r.cleared.is_empty(),"脱战可重来")
			r.outside=r.camps[group].at
			r.door_time=0
			r.update(DT,Vector2.ZERO,false,false)
			clear(r.battle)
			r.update(DT,Vector2.ZERO,false,false)
			check(r.camps[group].id in r.cleared,"清怪")
			resume(r)
			for failure in ["away","broken",""]:
				r.outside=r.camps[0].at
				r.door_time=0
				r.interact()
				var b := r.battle
				check(b!=null and b.field.post==r.outside and b.tower_hp==100,"原地敲钟")
				if not b:
					break
				resume(r)
				if failure=="away":
					b.hero.pos=town.ground(r.outside+Vector2(350,0))
					b._waves(4.95)
					check(not b.is_failed,"未满五秒")
					b._waves(0.06)
				elif failure=="broken":
					b.tower_hp=0
					b._waves(DT)
				clear(b)
				r.update(DT,Vector2.ZERO,false,false)
				check(b.is_failed==(failure!="") and r.phase=="walk","守塔结束 "+failure)
				if failure=="":
					check(b.is_defended and b.hold>=(12 if family else 16) and "tower0" in r.cleared,"守满时长")
				resume(r)
	for chapter in [1,2]:
		var r := Trip.new(chapter,0,true,1022,town)
		r.begin_chapter(false)
		for site in r.camps:
			if site.kind!="elite" or site.chapter!=chapter:
				continue
			r.outside=site.at
			r.door_time=0
			r.update(DT,Vector2.ZERO,false,false)
			check(r.camp>=0 and r.plan.is_elite,"精英靠近即战")
			if not r.battle:
				continue
			clear(r.battle)
			r.update(DT,Vector2.ZERO,false,false)
			check(site.id in r.cleared and r.card_sets.size()==2,"精英遗物二选一")
			r.choose(0)
	_patrols(town)
	print("Seamless: ",checks," checks, ",failures," failures")
	quit(int(failures>0))

func _patrols(town: Trip.Town) -> void:
	var r:=Trip.new(4,0,true,1022,town)
	r.begin_chapter(false)
	var seen:={}
	for site in r.camps:
		if site.kind!="pack":
			continue
		var standard:=Trip.Camps.encounter(town,site,1022,false)
		check(standard.formation=="" and standard.wave(0).size()==4,"标准路边怪沿用原规则")
		for number in [1022,314159,852,5124,14342]:
			var plan:=Trip.Camps.encounter(town,site,number,true)
			var group:=plan.wave(0)
			var max_size:int=[4,5,5,6,6][site.chapter]
			check(group.size() in [max_size-1,max_size] and group.count("orange")<=1,"亲子路边怪数量和投手上限")
			check(plan.damage==4 and plan.hp_scale==[0.80,1.08,1.38,1.66,1.92][site.chapter],"仅按街区调耐久")
			check(Trip.Camps.encounter(town,site,number,true).wave(0)==group,"怪群可复测")
			if plan.formation in seen:
				continue
			seen[plan.formation]=true
			var b:=Battle.new(plan,r.kit)
			b.spawn_wave(0)
			check(b.enemies.size()==group.size(),"整组预先入场")
			if plan.formation=="support":
				check(b.enemies[-1].stagger==1.5 and b.enemies[0].stagger==0,"侧巷增援延迟出动")
				for i in 92:
					b.update(DT,Vector2.ZERO,false,false)
				check(b.enemies[-1].stagger<=0,"增援开始追击")
	check(seen.size()==3,"集中、分散、增援都有覆盖")

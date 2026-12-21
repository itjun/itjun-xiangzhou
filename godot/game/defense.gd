extends RefCounted

const Growth := preload("res://game/growth.gd")
const RADIUS := Vector2(460,345)
const SIEGE := -2
const CHASE := -3
const WAVES := [
	["walker","walker","walker","runner"],
	["runner","walker","orange","pot","walker"],
	["door","runner","walker","drum","orange","frog","pot"]
]
var index := -1
var kind := 0
var center := Vector2.INF
var hp := 0
var maximum := 0
var left := 0.0
var outside := 0.0
var delay := 0.0
var wave := 0
var flash := 0.0
var result := ""

func active() -> bool:
	return index>=0

func progress() -> float:
	return clampf(1.0-left/Growth.SECONDS[kind],0,1)

func begin(game, id: int) -> void:
	index=id
	kind=game.run.growth.kind(index)
	center=game.plan.towers[index]
	maximum=[180,235,320][kind]
	hp=maximum
	left=Growth.SECONDS[kind]
	delay=1.1
	wave=0
	outside=0
	flash=0
	result=""
	var f=game.fight
	f.enemies=f.enemies.filter(func(z):return z.stage!=-1)
	f.effect("ring",center,Growth.COLORS[kind],180,0.6)
	f.sound("tower-chime")
	game.message("站在光圈里，别让追兵打坏"+Growth.TITLES[kind])

func damage(amount: int, f) -> void:
	if not active() or hp<=0:
		return
	hp=maxi(0,hp-amount)
	flash=0.23
	f.effect("text",center-Vector2(0,124),Color("ff987e"),22,0.7,"−"+str(amount))
	f.sound("block")

func _wave(game) -> void:
	var f=game.fight
	var count := 0
	for z in f.enemies:
		if z.stage in [SIEGE,CHASE] and z.hp>0:
			count+=1
	var size: int=[3,4,5][kind]+int(wave>3)
	var limit: int=[9,15,18][kind]
	var growth: Growth=game.run.growth
	size=clampi(size+growth.extra_enemies(size,wave),0,maxi(0,limit+growth.extra_enemies(limit)-count))
	for j in size:
		var direction := Vector2.RIGHT.rotated((wave*1.68+j*TAU/size))
		var pos := Vector2.INF
		for attempt in 12:
			var p: Vector2=f.map.safe(center+direction*RADIUS*1.27)
			if p.is_finite() and p.distance_to(f.hero.pos)>245 and p.distance_to(center)>310:
				var route: PackedVector2Array=f.map.path(p,center)
				if not route.is_empty() and route.size()<32:
					pos=p
					break
			direction=direction.rotated(0.53)
		if not pos.is_finite():
			continue
		var group: Array=WAVES[kind]
		var type: String=group[(j+wave)%group.size()]
		var siege := j%2==0 and type!="runner"
		var z=f.spawn(type,pos,SIEGE if siege else CHASE,kind==2 and wave%3==2 and j==0)
		f.effect("ring",z.pos,Color("c895ff"),62,0.6)
	wave+=1
	delay=[5.0,4.5,4.8][kind]

func tick(game, dt: float) -> void:
	var f=game.fight
	flash=maxf(0,flash-dt)
	if ((f.hero.pos-center)/RADIUS).length()>1:
		outside+=dt
	else:
		outside=0
		left=maxf(0,left-dt)
	if hp<=0 or outside>=5 or left<=0:
		var success := hp>0 and outside<5
		f.enemies=f.enemies.filter(func(z):return z.stage not in [SIEGE,CHASE])
		f.effect("ring",center,Growth.COLORS[kind],300,0.65)
		if success and game.run.growth.award(index,game.run.hero_id):
			game.run.camp=index
			game.is_dirty=true
			result="defended"
		else:
			result="abandoned" if hp>0 else "fallen"
			game.message("继续出发吧，想再试就回来打箱子")
			game.cooldowns["tower"]=4.0
		index=-1
		center=Vector2.INF
		game.ambush_delay=5
		game.guide.clear()
		game.guide_timer=0
		return
	delay-=dt
	if delay<=0:
		_wave(game)

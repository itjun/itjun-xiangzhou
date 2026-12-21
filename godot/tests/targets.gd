extends RefCounted

# 统一用 20 秒固定距离的持续命中测单体与五怪，大招就绪就放。正式关卡另测走位和失误。
const Battle := preload("res://game/expedition/battle.gd")
const Plan := Battle.Plan
const Field := Battle.Field
const Kit := Battle.Kit
const W := Battle.Weapons

static func measure(source: Kit, count: int, seconds := 20) -> float:
	var kit := Kit.new(source.hero_id,source.weapon%2==1)
	if not kit.restore(source.snapshot()):
		return 0.0
	var b := Battle.new(Plan.new(0,1,101),kit)
	var pts := [Vector2(111,0),Vector2(151,30),Vector2(149,-39),Vector2(211,-72),Vector2(235,82)]
	var total := 0.0
	for i in count:
		var z := b.spawn("walker",b.hero.pos+pts[i]*Field.PLANE)
		z.maximum=100000
		z.hp=z.maximum
		z.is_leader=count==1
		z.delay=999
		z.speed=0
	for t in seconds*60:
		for z in b.enemies:
			z.pos=z.origin
		if b.cooldown<=0:
			W.cast(b)
			W.cast(b)
		b.update(1.0/60,Vector2.ZERO,true,false)
		b.sounds.clear()
	for z in b.enemies:
		total+=z.maximum-z.hp
	return total/seconds

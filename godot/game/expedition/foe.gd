extends "res://game/actor.gd"

const Field := preload("res://game/expedition/field.gd")
var serial := 0
var is_breaker := false
var is_fake := false
var is_guarded := false
var is_charging := false
var fan_hit := -1
var trail_id := -1
var cold := 0
var pushes := 0
var hits := 0
var cracks := 0
var reveal := 0
var calls := 0
var break_time := 0.0
var crack_wait := 0.0
var crack_lock := 0.0
var fire_age := 0.0
var ash := 0.0
var ash_wait := 0.0
var ember_wait := 0.0
var bounce_wait := 0.0
var stagger := 0.0
var radius := 0.0
var angle := 0.0
var reach := 0.0
var dash_end := Vector2.ZERO
var is_second := false
var is_drummer := false
var damage_fraction := 0.0
var ice_factor := 1.0

func _init(type := "walker", here := Vector2.ZERO, health := 1, move_speed := 1.0, damage := 1, size := 80.0) -> void:
	super(type,here,health,move_speed,damage,size)

func step(to: Vector2) -> void:
	var facing := face
	super(to)
	if windup>0:
		face=facing

func hits_at(field: Field, point: Vector2) -> bool:
	return in_danger(point) and (attack_kind not in ["swipe","beat"] or field.can_see(pos,point))

# 绘图和命中使用同一组地面几何。冲刺只伤害经过的窄带。
func in_danger(point: Vector2) -> bool:
	if attack_kind in ["throw","stomp","beat","bomb"]:
		return Field.area_distance(aim,point)<=radius
	if attack_kind=="dash":
		var hit := Geometry2D.get_closest_point_to_segment(point/Field.PLANE,pos/Field.PLANE,aim/Field.PLANE)
		return (point/Field.PLANE).distance_to(hit)<=radius
	var delta := (point-pos)/Field.PLANE
	return delta.length()<=reach and (delta.is_zero_approx() or absf((face/Field.PLANE).angle_to(delta))<=angle)

func update_timers(dt: float) -> void:
	tick(dt)
	break_time=maxf(0,break_time-dt)
	crack_wait=maxf(0,crack_wait-dt)
	crack_lock=maxf(0,crack_lock-dt)
	stagger=maxf(0,stagger-dt)
	ember_wait=maxf(0,ember_wait-dt)
	bounce_wait=maxf(0,bounce_wait-dt)


extends RefCounted

var kind: String
var pos: Vector2
var origin: Vector2
var face := Vector2.DOWN
var stride := 0.0
var is_walking := false
var hp: int
var maximum: int
var speed: float
var power: int
var height: float
var hurt := 0.0
var attack := 0.0
var delay := 0.0
var chill := 0.0
var burn := 0.0
var burn_tick := 0.0
var mark := 0.0
var freeze := 0.0
var expose := 0.0
var windup := 0.0
var duration := 0.0
var charge := 0.0
var attack_kind := ""
var aim := Vector2.ZERO
var takeoff := Vector2.ZERO
var attack_count := 0
var stage := -1
var is_elite := false
var is_leader := false
var is_awake := true
var path_timer := 0.0
var next := Vector2.ZERO
var idle := 0.0

func _init(type: String, here: Vector2, health: int, move_speed: float, damage: int, size: float) -> void:
	kind = type
	pos = here
	origin = here
	maximum = health
	hp = health
	speed = move_speed
	power = damage
	height = size

func tick(dt: float) -> void:
	delay = maxf(0,delay-dt)
	attack = maxf(0,attack-dt)
	hurt = maxf(0,hurt-dt)
	chill=maxf(0,chill-dt)
	mark=maxf(0,mark-dt)
	freeze = maxf(0,freeze-dt)
	expose = maxf(0,expose-dt)
	path_timer -= dt
	is_walking = false

func step(to: Vector2) -> void:
	var delta := to-pos
	if delta.length_squared()<0.001:
		return
	if attack<=0:
		face = delta.normalized()
	stride = fmod(stride+delta.length()/(height*0.86),1.0)
	pos = to
	is_walking = true

func sprite() -> String:
	match kind:
		"boss": return "brute"
		"frog": return "hopper"
		"door": return "walker"
		"drum": return "drummer"
	return kind

func frame() -> int:
	# 5 个视角，朝左的三向镜像。两次跨步之间经过立姿。
	var row := clampi(roundi(absf(Vector2.DOWN.angle_to(face))/(PI/4)),0,4)
	if attack>0 or windup>0 or charge>0:
		return row*4+3
	if is_walking:
		return row*4+[1,0,2,0][int(stride*4)%4]
	return row*4

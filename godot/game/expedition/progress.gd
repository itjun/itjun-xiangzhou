extends RefCounted

const Journey := preload("res://game/journey.gd")
const Plan := preload("res://game/expedition/plan.gd")
const Battle := preload("res://game/expedition/battle.gd")
const Foe := preload("res://game/expedition/foe.gd")
const WALK_VERSION := 43
const TALE_VERSION := 42
const SLOT := "user://valley-walk-v5.json"
const RECORDS := "user://valley-walk-times.json"
const OMIT := ["plan","kit","field","hero","enemies","sounds","voice","effects"]
const FOE_TYPES := ["walker","runner","orange","pot","drum","door","frog","boss"]

# 保留向量、整型种子和倒计时精度。只解码无对象的 Variant，字段以本地脚本声明为准。
static func capture(source: RefCounted, omit := []) -> Dictionary:
	var result := {}
	for property in source.get_property_list():
		var key: String=property.name
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and key not in omit:
			result[key]=source.get(key)
	return result.duplicate(true)

static func apply(source: RefCounted, state: Dictionary, omit := []) -> bool:
	for key in capture(source,omit):
		if not state.has(key) or typeof(source.get(key))!=typeof(state[key]):
			return false
		if state[key] is Vector2 and not state[key].is_finite():
			return false
		if state[key] is float and not is_finite(state[key]):
			return false
		source.set(key,state[key])
	return true

static func combat(b: Battle) -> Dictionary:
	var data := capture(b,OMIT)
	data.hero=capture(b.hero)
	data.enemies=[]
	for z in b.enemies:
		data.enemies.append(capture(z))
	return data

# 在重建战场前检查会影响地形、护盾或地图分支的字段。
static func flags_ok(flags) -> bool:
	if not flags is Dictionary:
		return false
	for key in flags:
		match key:
			"lane","lure","hay","valve","rail":
				if not flags[key] is int or flags[key] not in [0,1]:
					return false
			"shield","apples":
				if not flags[key] is int or flags[key]<0 or flags[key]>25:
					return false
			"ward","barricade","guarantee","quick","oil","scout","key","fuse","pendulum","stamp","ticket","power","train_key","rally","鼓劲","赶路":
				if not flags[key] is bool:
					return false
			_: return false
	return true

static func _events_ok(events: Array, schema: Dictionary) -> bool:
	if events.size()>64:
		return false
	for event in events:
		if not event is Dictionary:
			return false
		for key in schema:
			if typeof(event.get(key))!=schema[key]:
				return false
			if event[key] is Vector2 and not event[key].is_finite():
				return false
			if event[key] is float and not is_finite(event[key]):
				return false
	return true

static func resume(b: Battle, data: Dictionary) -> bool:
	if not data.get("hero") is Dictionary or not data.get("enemies") is Array or data.enemies.size()>24:
		return false
	if not apply(b,data,OMIT) or not apply(b.hero,data.hero):
		return false
	# 玩家可能站在已经开启的水闸中间。先恢复通道，再检查脚下是否可通行。
	if b.is_switched and b.field.gate.has_area():
		b.field.set_gate("water",b.field.gate,false)
	if b.gathered<0 or b.gathered>7 or b.escort!=Vector2.ZERO and not b.field.bounds.has_point(b.escort):
		return false
	if b.spirit_id< -1 or b.spirit_id>3 or b.spirit>0 and b.spirit_id<0:
		return false
	if b.combat_seconds<0 or b.combat_seconds>b.time or b.total_damage<0 or b.supply not in Battle.Kit.SUPPLIES+[""]:
		return false
	if not _events_ok(b.shots,{"p":TYPE_VECTOR2,"v":TYPE_VECTOR2,"focus":TYPE_VECTOR2,"left":TYPE_FLOAT,"id":TYPE_INT,
		"returning":TYPE_BOOL,"hit":TYPE_ARRAY,"age":TYPE_FLOAT,"kind":TYPE_INT}):
		return false
	for shot in b.shots:
		if shot.kind!=b.kit.weapon or shot.hit.size()>24 or not b.field.bounds.grow(96).has_point(shot.p):
			return false
	if not _events_ok(b.pending_skill,{"at":TYPE_VECTOR2,"wait":TYPE_FLOAT,"power":TYPE_FLOAT,"index":TYPE_INT,"last":TYPE_BOOL}):
		return false
	if not _events_ok(b.trails,{"at":TYPE_VECTOR2,"id":TYPE_INT,"left":TYPE_FLOAT}):
		return false
	var is_clear := b.field.free_at(b.hero.pos)
	if b.plan.town and b.is_cleared:
		is_clear=b.plan.town.free_at(b.hero.pos)
	if b.hero.kind!=b.kit.C.HEROES[b.kit.hero_id].id or not is_clear:
		return false
	for state in data.enemies:
		var enemy := Foe.new()
		if not state is Dictionary or not apply(enemy,state) or enemy.kind not in FOE_TYPES or enemy.maximum<1:
			return false
		if enemy.hp<0 or enemy.hp>enemy.maximum or enemy.height<=0 or not b.field.bounds.has_point(enemy.pos):
			return false
		if enemy.attack_kind not in ["","swipe","dash","stomp","beat","bomb","throw","call"]:
			return false
		b.enemies.append(enemy)
	return b.wave>=0 and b.wave<=6 and b.tower_hp>=0 and b.tower_hp<=100 and b.hold>=0 and b.hold<26

static func store(path: String, run) -> bool:
	var contents := {"version":WALK_VERSION if "town" in run else Plan.VERSION,"story":run.story,"stage":run.stage,
		"hero":run.kit.hero_id,"seed":run.seed_value,"family":run.is_family,"phase":run.phase}
	if "town" in run and run.tale:
		contents.version=TALE_VERSION
	if run.phase!="won" and (run.phase!="lost" or run.is_family):
		var packed := var_to_bytes(run.snapshot())
		contents.state=Marshalls.raw_to_base64(packed.compress(FileAccess.COMPRESSION_DEFLATE))
		contents.length=packed.size()
		contents.check=contents.state.hash()
	return Journey.write(path,contents)

static func unpack(data: Dictionary) -> Dictionary:
	# JSON 把版本号读成浮点数，数组的 in 会把 42.0 和 42 当作两种值。
	var version=data.get("version")
	if version!=WALK_VERSION and version!=TALE_VERSION and version!=Plan.VERSION:
		return {}
	if not data.get("state") is String or not Journey._integer(data.get("length"),524288) or data.length<1:
		return {}
	if data.get("check")!=data.state.hash() or data.state.length()>65000:
		return {}
	var raw := Marshalls.base64_to_raw(data.state).decompress(int(data.length),FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=int(data.length):
		return {}
	var parsed = bytes_to_var(raw)
	if not parsed is Dictionary or (data.version!=Plan.VERSION)!=parsed.has("street"):
		return {}
	if (data.version==TALE_VERSION)!=parsed.has("tale"):
		return {}
	return parsed

static func best_path(prefix: String, family: bool) -> String:
	return prefix+(".family" if family else ".standard")

static func record(prefix: String, run) -> bool:
	var recap := Journey.new()
	recap.hero_id=run.kit.hero_id
	recap.story=run.story
	recap.kills=run.kills
	recap.elapsed=run.elapsed
	return recap.record(best_path(prefix,run.is_family))


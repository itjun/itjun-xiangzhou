extends RefCounted

const C := preload("res://game/catalog.gd")
const Growth := preload("res://game/growth.gd")
const FILE := "user://valley-v1.json"
const BEST := "user://valley-record.json"
var growth := Growth.new()
var hero_id := 0
var is_key := false
var lights: Array = []
var supplies: Array = []
var is_fair := false
var is_boss := false
var is_latch_open := false
var is_cart_moved := false
var is_won := false
var last := 1
var elapsed := 0.0
var kills := 0
var retries := 0
var shields := 0
var lanterns := 0

func hero() -> Dictionary:
	return C.HEROES[hero_id]

func max_hp() -> int:
	return hero().hp + (20 if supplies.has(15) else 0) + growth.rank("heart")*12 + growth.rank("apple")*8

func speed() -> float:
	var multiplier := 1.15 if lights.has(4) else 1.0
	if supplies.has(1):
		multiplier += 0.06
	return hero().speed * (multiplier + growth.rank("boots")*0.06 + growth.rank("feather")*0.03)

func cooldown() -> float:
	return C.cooldown(hero(),lights) - (1 if supplies.has(6) else 0) - growth.rank("echo")*2

func light(station: int) -> void:
	if station in C.STATIONS and station not in lights:
		lights.append(station)
		growth.pending.append("station:"+str(station))

func targets() -> Array:
	if not is_key:
		return [0]
	if lights.size()<3:
		return C.STATIONS.filter(func(id): return not lights.has(id))
	return [11] if is_fair else [9]

func snapshot() -> Dictionary:
	return {"version":2,"growth":growth.snapshot(),"hero":hero_id,"key":is_key,"lights":lights.duplicate(),
		"latch":is_latch_open,"cart":is_cart_moved,"supplies":supplies.duplicate(),"fair":is_fair,"boss":is_boss,"checkpoint":last,
		"seconds":elapsed,"kills":kills,"retries":retries,"shields":shields,"lanterns":lanterns}

static func _integer(n, limit: int) -> bool:
	return (n is int or n is float) and n>=0 and n<=limit and n==int(n)

static func _valid_ids(value, allowed: Array) -> bool:
	if not value is Array or value.size()>allowed.size():
		return false
	var seen := {}
	for id in value:
		if not _integer(id,100) or not allowed.has(int(id)) or seen.has(int(id)):
			return false
		seen[int(id)] = true
	return true

func restore(data: Dictionary) -> bool:
	if not _integer(data.get("version"),2) or data.version<1 or not _integer(data.get("hero"),C.HEROES.size()-1):
		return false
	if not _valid_ids(data.get("lights"),C.STATIONS) or not _valid_ids(data.get("supplies"),range(17)):
		return false
	for field in ["latch","cart"]:
		if not data.get(field,false) is bool:
			return false
	for field in ["key","fair","boss"]:
		if not data.get(field) is bool:
			return false
	for field in ["kills","retries","checkpoint","shields","lanterns"]:
		if not _integer(data.get(field),100000000):
			return false
	if not valid_seconds(data.get("seconds")):
		return false
	if data.lanterns>3 or data.shields>Growth.SHIELD_LIMIT or data.boss and not data.fair or data.fair and data.lights.size()!=3:
		return false
	var checkpoint := 1
	if data.key:
		checkpoint = 0
	elif data.lights.size()>0:
		return false
	if not data.lights.is_empty():
		checkpoint = int(data.lights[-1])
	if data.fair:
		checkpoint = 9
	if data.boss:
		checkpoint = 11
	if checkpoint!=int(data.checkpoint):
		return false
	var progress := Growth.new()
	if data.version==1:
		for station in data.lights:
			progress.pending.append("station:"+str(int(station)))
	elif not data.get("growth") is Dictionary or not progress.restore(data.growth,int(data.hero),data.lights):
		return false
	growth=progress
	hero_id = int(data.hero)
	is_key = data.key
	is_fair = data.fair
	is_boss = data.boss
	is_won = false
	is_latch_open = data.get("latch",false)
	is_cart_moved = data.get("cart",false)
	lights = data.lights.map(func(v): return int(v))
	supplies = data.supplies.map(func(v): return int(v))
	last = checkpoint
	elapsed = data.seconds
	kills = int(data.kills)
	retries = int(data.retries)
	shields = int(data.shields)
	lanterns = int(data.lanterns)
	return true

static func valid_seconds(value) -> bool:
	return (value is float or value is int) and is_finite(value) and value>=0 and value<=315360000

static func _web_store(path: String):
	if OS.has_feature("web") and path.begins_with("user://"):
		return JavaScriptBridge.get_interface("valleyRecords")
	return null

static func exists(path: String) -> bool:
	var store = _web_store(path)
	if store:
		return store.hasRecord(path.get_file())
	return FileAccess.file_exists(path)

static func read(path: String) -> Dictionary:
	var store = _web_store(path)
	if store:
		var record = JSON.parse_string(store.readRecord(path.get_file()))
		return record if record is Dictionary else {}
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>65536:
		return {}
	var parsed := JSON.new()
	if parsed.parse(file.get_as_text())!=OK or not parsed.data is Dictionary:
		return {}
	return parsed.data

static func write(path: String, data: Dictionary) -> bool:
	var store = _web_store(path)
	if store:
		return store.putRecord(path.get_file(),JSON.stringify(data))
	var temp := path+".new"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var is_ok := file.get_error()==OK
	file.close()
	if not is_ok or read(temp).is_empty():
		return false
	return DirAccess.rename_absolute(temp,path)==OK

func save(path: String = FILE) -> bool:
	if is_won:
		var store = _web_store(path)
		if store:
			return store.putRecord(path.get_file(),"")
		return not FileAccess.file_exists(path) or DirAccess.remove_absolute(path)==OK
	# 只在首次升级本游戏 v1 文件时留下原档，写失败不覆盖旧进度。
	var previous := read(path)
	if previous.get("version")==1:
		var backup := path+".bak"
		var store = _web_store(path)
		if store:
			if not exists(backup) and not store.putRecord(backup.get_file(),store.readRecord(path.get_file())):
				return false
		else:
			var original := FileAccess.get_file_as_bytes(path)
			if original.is_empty():
				return false
			var number := 1
			while exists(backup) and FileAccess.get_file_as_bytes(backup)!=original:
				number+=1
				backup=path+".bak."+str(number)
			if not exists(backup):
				var copy := backup+".new"
				if DirAccess.copy_absolute(path,copy)!=OK or FileAccess.get_file_as_bytes(copy)!=original:
					return false
				if DirAccess.rename_absolute(copy,backup)!=OK:
					return false
		if read(backup).is_empty():
			return false
	return write(path,snapshot())

func record(path: String = BEST) -> bool:
	var data := read(path)
	var old = data.get("seconds")
	if valid_seconds(old) and old>0 and old<=elapsed:
		return true
	return write(path,{"seconds":elapsed,"hero":hero_id,"kills":kills})

extends SceneTree

# 逐帧核对实际导入纹理，并遍历全镇用到的材质。可对导出后的 PCK 单独执行。
const Art := preload("res://ui/art.gd")
const World := preload("res://ui/world.gd")
const Faces := preload("res://ui/facades.gd")
const Town := preload("res://game/town.gd")
const C := preload("res://game/catalog.gd")
var checks := 0
var failures := 0

func check(is_ok: bool, label: String) -> void:
	checks+=1
	if not is_ok:
		printerr(label)
		failures+=1

func sheets(art: Art) -> void:
	for key in art.regions:
		var image: Texture2D=art.pages[key]
		var boxes: Array=art.regions[key]
		var is_valid := image!=null and not boxes.is_empty()
		for frame: Rect2 in boxes:
			is_valid=is_valid and frame.has_area() and Rect2(Vector2.ZERO,image.get_size()).encloses(frame)
		check(is_valid,"图集裁片超出边界 "+key)
	for i in C.HEROES.size():
		var key: String=C.HEROES[i].id
		var required: float=C.HERO_HEIGHT[i]*2160.0/C.INDOORS.y
		for part in [key,key+"_back"]:
			var poses: Array=art.regions[part]
			check(poses.size()==(12 if part==key else 8) and Art.PIVOTS[part].size()==poses.size(),"站姿、两种迈步和攻击的锚点 "+part)
			check(poses.all(func(r):return r.size.y>=required),"4K 下英雄源图过小 "+part)
	for i in 5:
		var name := "brute" if i==0 else "brute_"+str(i)
		check(art.regions[name].size()==4,"大脚怪四种姿态 "+name)
	check(art.regions.dodge_family.size()==8,"女侠滑步和火焰侧跃")
	for i in Art.BOX_REGIONS.size():
		var region: Rect2=Art.BOX_REGIONS[i]
		check(Rect2(Vector2.ZERO,Art.CASKETS.get_size()).encloses(region) and region.size.x>=235,"箱盖状态图 "+str(i))
		if i%2==1:
			check(region.size.y>Art.BOX_REGIONS[i-1].size.y,"开盖要比合盖高")

func town_art(art: Art) -> void:
	var town := Town.new()
	var faces := Faces.new()
	for id in faces.faces:
		var record: Dictionary=faces.faces[id]
		var tex: Texture2D=load(record.path)
		check(tex!=null and Rect2(Vector2.ZERO,tex.get_size()).encloses(record.src),"立面 "+id)
	var used := {}
	for items in town.visuals.values():
		for item in items:
			var id: String=item.art+"-"+str(item.index)
			if used.has(id):
				continue
			used[id]=true
			if id in faces.faces:
				continue
			var sheet: String=item.art
			var slot: int=item.index
			if id in World.MARKET:
				sheet="market"
				slot=World.MARKET[id]
			elif id in World.PAVILIONS:
				sheet="pavilions"
				slot=World.PAVILIONS[id]
			check(art.regions.has(sheet) and slot>=0 and slot<art.regions[sheet].size(),"场景缺图 "+id)
	for i in C.HOUSES.size():
		var row: Array=C.HOUSES[i]
		var door := C.door(i)
		var center := door-Vector2((row[4]-0.5)*row[5],44)
		var room: Texture2D=load("res://art/rooms/room%d.webp"%i)
		check(room!=null and room.get_width()>=1536 and room.get_height()>=1024,"房间分辨率 "+str(i))
		check(town.free_at(door) and not town.free_at(center-Vector2(0,27)),"房屋与入口错位 "+str(i))
	check(C.BRIDGES.size()==4 and C.HOUSES.size()==18 and C.ZONES.size()==12,"四桥、十八间房和十二个街区")

func _initialize() -> void:
	var art := Art.new()
	sheets(art)
	town_art(art)
	print("Assets: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

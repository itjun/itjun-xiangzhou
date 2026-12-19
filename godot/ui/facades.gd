extends RefCounted

# 各立面的绘制范围去掉透明外边，脚底锚点和地图碰撞仍用世界坐标。
# 这里只保留原图边界。门洞和建筑占地的横向位置共用 C.HOUSES。
const REGIONS := {
	"homes-0":[7,17,1250,1229],
	"homes-1":[0,50,1254,1228],
	"homes-2":[0,4,1254,1243],
	"homes-3":[42,4,1242,1245],
	"homes-4":[4,5,1251,1242],
	"homes-5":[4,140,1250,1152],
	"homes-6":[3,7,1251,1224],
	"homes-7":[7,79,1250,1215],
	"homes-8":[11,25,1244,1233],
	"homes-9":[8,22,1246,1234],
	"homes-10":[21,2,1233,1250],
	"homes-11":[4,95,1251,1165],
	"shops-0":[4,22,1249,1240],
	"shops-1":[7,63,1253,1181],
	"shops-2":[4,7,1248,1244],
	"shops-3":[2,10,1253,1247],
	"shops-4":[12,28,1242,1230],
	"buildings-0":[8,15,1529,1007],
	"buildings-1":[97,7,1439,1012],
	"buildings-2":[7,39,1532,960],
	"buildings-3":[0,2,1536,1010],
	"moving-0":[203,3,1053,1249],
	"shops-6":[12,5,1243,1237],
	"shops-7":[79,6,1175,1248],
	"shops-9":[10,37,1246,1206],
	"shops-10":[3,81,1249,1182],
	"shops-11":[1,2,1253,1245],
	"moving-1":[22,13,1232,1229],
	"moving-2":[20,16,1233,1229],
	"moving-7":[9,4,1246,1251],
	"major-0":[31,7,1222,1254],
	"major-4":[50,0,1202,1253],
}
const C := preload("res://game/catalog.gd")
const LIMIT := 9
var faces := {}
var textures := {}
var in_frame: Array[Texture2D] = []
var pending := {}
var last := Vector2.INF

func _init() -> void:
	for name in REGIONS:
		var data: Array=REGIONS[name]
		var path: String = "res://art/facades/"+name+".webp"
		var src := Rect2(data[0],data[1],data[2]-data[0],data[3]-data[1])
		faces[name]={"path":path,"src":src,"ratio":src.size.y/src.size.x}

func _remember(path: String, texture: Texture2D) -> void:
	if not texture:
		return
	if textures.size()>=LIMIT:
		textures.erase(textures.keys()[0])
	textures[path]=texture

func _request(path: String) -> void:
	if path in textures or path in pending or pending.size()>=5:
		return
	if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
		pending[path]=true

func finish_loading() -> void:
	for path in pending:
		ResourceLoader.load_threaded_get(path)
	pending.clear()

func get_texture(path: String) -> Texture2D:
	var texture: Texture2D
	if path in textures:
		texture=textures[path]
		textures.erase(path)
		textures[path]=texture
		return texture
	if pending.erase(path):
		texture=ResourceLoader.load_threaded_get(path)
	else:
		texture=load(path)
	_remember(path,texture)
	return texture

# 提前一段路加载即将进入画面的建筑和房间。读档或测试直接到门口时仍可立即获取。
func prepare(town, here: Vector2) -> void:
	for path in pending.keys():
		var state := ResourceLoader.load_threaded_get_status(path)
		if state!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			get_texture(path)
	if last.distance_squared_to(here)<224*224:
		return
	last=here
	for id in C.HOUSES.size():
		if C.door(id).distance_squared_to(here)<1050*1050:
			_request("res://art/rooms/room%d.webp"%id)
	for item in town.visible(here-Vector2(1540,1100),Vector2(3080,2200)):
		if item.art not in ["homes","shops","buildings","moving","major"]:
			continue
		var name: String=item.art+"-"+str(item.index)
		if name in faces:
			_request(faces[name].path)
			if name=="moving-0":
				_request(faces["moving-1"].path)
			elif name=="buildings-2":
				_request(faces["moving-2"].path)

func draw(node: Node2D, name: String, at: Vector2, w: float, tint: Color) -> void:
	var face: Dictionary=faces[name]
	var span := Vector2(w,w*face.ratio)
	if name=="shops-3":
		# 裁缝铺门洞有一片半透明的薄纱，背后应是室内暗部。
		node.draw_rect(Rect2(at-Vector2(w*0.079,span.y*0.34),Vector2(w*0.158,span.y*0.33)),Color("321c12")*tint)
	# 绘图命令只保留资源句柄。同一帧后面的取图可能淘汰前面的图，要一直持有到下次重绘。
	var texture := get_texture(face.path)
	in_frame.append(texture)
	node.draw_texture_rect_region(texture,Rect2(at-Vector2(span.x*0.5,span.y),span),face.src,tint)

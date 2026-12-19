extends RefCounted

const FONT := preload("res://art/story.ttf")
const SPIRIT := preload("res://art/guide/spirit.webp")
const CASKETS := preload("res://art/guide/caskets.webp")
const BOX_REGIONS := [Rect2(13,175,598,425),Rect2(635,4,605,598),Rect2(9,783,609,442),Rect2(635,630,608,595)]
const TOWN := preload("res://art/town.webp")
const Actor := preload("res://game/actor.gd")
const ACTORS := ["sister","sister_back","dad","dad_back","mom","mom_back","little","little_back","walker","pot","orange","runner","hopper",
	"brute","brute_1","brute_2","brute_3","brute_4","drummer","dodge_family"]
# 头发和动作伸到身体两侧时，按每帧的腰胯中心对齐脚下的碰撞点。
const PIVOTS := {
	"sister":[0.62,0.63,0.62,0.56,0.68,0.67,0.67,0.55,0.74,0.65,0.65,0.55],
	"sister_back":[0.69,0.62,0.62,0.56,0.66,0.60,0.60,0.52],
	"mom":[0.55,0.54,0.54,0.47,0.58,0.52,0.52,0.42,0.59,0.52,0.52,0.42],
	"mom_back":[0.6,0.55,0.55,0.45,0.58,0.55,0.55,0.45],
	"dad":[0.56,0.57,0.57,0.5,0.62,0.58,0.58,0.5,0.68,0.59,0.59,0.51],
	"dad_back":[0.62,0.56,0.56,0.48,0.58,0.55,0.55,0.49],
	"little":[0.5,0.5,0.5,0.46,0.55,0.51,0.51,0.45,0.63,0.53,0.53,0.53],
	"little_back":[0.53,0.55,0.55,0.45,0.50,0.50,0.50,0.43]
}
const INK := Color("132e30")
const CREAM := Color("fff4d1")
const GOLD := Color("ffda7b")
const DARK := Color("102c2eeb")
var pages := {}
var boxes := {}
var regions := {}
var font := FontVariation.new()

func _init() -> void:
	font.base_font=FONT
	font.variation_embolden=0.32
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/atlas.json"))
	for name in layout:
		var folder := "actors" if name in ACTORS else "props"
		pages[name]=load("res://art/"+folder+"/"+name+".webp")
		var cells: Array[Rect2] = []
		for rect in layout[name]:
			cells.append(Rect2(rect[0],rect[1],rect[2],rect[3]))
		regions[name]=cells

func width(text: String, size: int) -> float:
	return font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x

func label(node: CanvasItem, text: String, p: Vector2, size := 20, color := CREAM, center := false, stroke := 0) -> void:
	if center:
		p.x-=width(text,size)/2.0
	p=p.round()
	if stroke>0:
		node.draw_string_outline(font,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,stroke,INK)
	node.draw_string(font,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func panel(node: CanvasItem, rect: Rect2, color := DARK, radius := 12.0, edge := Color.TRANSPARENT, line := 1.5) -> void:
	var key := [color,radius,edge,line]
	if not boxes.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color=color
		style.set_corner_radius_all(roundi(radius))
		if edge.a>0:
			style.border_color=edge
			style.set_border_width_all(roundi(line))
		boxes[key]=style
	node.draw_style_box(boxes[key],rect)

func sprite(node: CanvasItem, sheet: String, id: int, foot: Vector2, w: float, tint := Color.WHITE) -> void:
	var rect: Rect2 = regions[sheet][id]
	var span := Vector2(w,w*rect.size.y/rect.size.x)
	node.draw_texture_rect_region(pages[sheet],Rect2(foot-Vector2(span.x/2,span.y),span),rect,tint)

static func companion(node: CanvasItem, pos: Vector2, width: float) -> void:
	var part := Rect2(48,76,791,714)
	var size := Vector2(width,width*part.size.y/part.size.x)
	node.draw_texture_rect_region(SPIRIT,Rect2(pos-size/2,size),part)

static func casket(node: CanvasItem, foot: Vector2, width: float, is_loot: bool, is_open: bool) -> void:
	var region: Rect2=BOX_REGIONS[int(is_loot)*2+int(is_open)]
	var size := Vector2(width,width*region.size.y/region.size.x)
	var tint := Color("bfad96") if is_open else Color.WHITE
	node.draw_texture_rect_region(CASKETS,Rect2(foot-Vector2(width/2,size.y),size),region,tint)

func item(node: CanvasItem, icon: int, pos: Vector2, size: float, angle := 0.0, tint := Color.WHITE) -> void:
	var src: Rect2 = regions.items[icon]
	var span := src.size * size / maxf(src.size.x,src.size.y)
	node.draw_set_transform(pos,angle)
	node.draw_texture_rect_region(pages.items,Rect2(-span/2,span),src,tint)
	node.draw_set_transform(Vector2.ZERO)

func person(node: CanvasItem, actor: Actor, at: Vector2, height: float, tint := Color.WHITE) -> void:
	var sheet := actor.sprite()
	if actor.kind=="pot" and actor.hp<=actor.maximum-38:
		sheet="walker"
	var frame := actor.frame()
	if sheet in ["sister","mom","dad","little"] and frame>=12:
		sheet+="_back"
		frame-=12
	elif sheet=="brute" and frame>=4:
		sheet+="_"+str(frame/4)
		frame%=4
	var pivot: float = PIVOTS[sheet][frame] if sheet in PIVOTS else 0.5
	var src: Rect2 = regions[sheet][frame]
	var w := height * src.size.x/src.size.y
	var flip := -1.0 if actor.face.x<0 else 1.0
	node.draw_set_transform(at,0,Vector2(flip,1))
	node.draw_texture_rect_region(pages[sheet],Rect2(-w*pivot,-height,w,height),src,tint)
	node.draw_set_transform(Vector2.ZERO)
	if actor.kind=="door" and actor.expose<=0:
		item(node,13,at+Vector2(flip*height*0.27,-height*0.38),height*0.86,-0.11*flip)

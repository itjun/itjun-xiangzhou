extends RefCounted

# 区域和门的位置用第三稿全图的 1536 × 1024 坐标标注。碰撞、导航、地图共用一套变换。
const SCALE := Vector2(25, 15)
const SIZE := Vector2(38400, 15360)
const SCREEN := Vector2(1344, 756)
const OUTDOORS := Vector2(1792, 1008)
const INDOORS := Vector2(1536, 864)
const HERO_HEIGHT := [86.0,101.0,96.0,81.5]
const MAP_IMAGE := Vector2(1536, 1024)
const ZONES := [
	["喷泉集市", 685, 481, "打败戴铁锅的僵尸，捡起金钥匙"],
	["南坡果园", 139, 755, "从果园出发，跟着精灵去喷泉集市"],
	["花园庄园", 246, 476, "借绿篱甩掉追兵，在主楼找庭院钥匙"],
	["西城门", 161, 314, "用岗亭的哨子引开门口的追兵"],
	["双风车田", 194, 128, "推动草捆，撞掉一排铁锅"],
	["钟楼高台", 762, 132, "踩金钟，打断鼓手的鼓声"],
	["林中遗迹", 1367, 123, "按顺序点亮三盏石灯，得到护盾"],
	["双轮工坊", 1296, 414, "打开水闸，让木门怪转身"],
	["木桥巷", 1065, 521, "四座桥都能过河，北边木桥更窄"],
	["星灯乐园", 1359, 764, "点亮摩天轮，清完两波追兵"],
	["红瓦街", 576, 723, "穿过旅店，绕到路障后面"],
	["末班车站", 710, 890, "躲开红圈和冲刺，趁大脚怪喘气时出手"]
]
# 房屋名、图上位置、一次性物资、门洞中心在立面中的横向比例、屋宽。
const HOUSES := [
	["果农小屋",107,868,"绷带",0.5,456],
	["酿果坊",176,691,"苹果汁",0.368,465],
	["庄园主楼",227,432,"庭院钥匙",0.5,730],
	["西门岗亭",98,385,"哨子",0.481,456],
	["麦田粮仓",118,201,"推车把手",0.501,510],
	["风车值班房",456,188,"保险丝",0.308,456],
	["钟表铺",652,106,"钟摆零件",0.318,456],
	["守桥人家",963,110,"盾牌",0.29,475],
	["花巷药房",486,444,"药草",0.494,456],
	["烘焙店",551,386,"面包",0.501,456],
	["桥头杂货铺",929,372,"诱饵",0.479,456],
	["水车维修间",1220,342,"扳手",0.316,505],
	["木料仓库",1460,443,"木板",0.501,545],
	["码头工具房",1271,540,"灯油",0.323,456],
	["红瓦旅店",554,713,"热汤",0.502,490],
	["裁缝铺",478,810,"护甲补片",0.497,456],
	["站长室",782,794,"车票纪念章",0.498,456],
	["候车大厅",690,895,"站台",0.5,740]
]
const STATIONS := [4,5,7]
const MISSION := [0,4,5,7,9,11]
const HEROES := [
	{"id":"sister","name":"姐姐","weapon":"飞来骨","skill":"九天雷鸣","hp":100,"speed":330,"power":28,"gap":0.72,"cd":11,"radius":530,"duration":1.35,"color":"ff92bd","icon":0,"sound":"boomerang","tip":"飞来骨折返引雷，滑步放电"},
	{"id":"dad","name":"爸爸","weapon":"雪花","skill":"冰川降临","hp":140,"speed":292,"power":34,"gap":0.5,"cd":12,"radius":540,"duration":1.6,"color":"78eeff","icon":1,"sound":"snow","tip":"雪花冻住追兵，翻滚留下冰霜"},
	{"id":"mom","name":"妈妈","weapon":"火球","skill":"烈焰花海","hp":110,"speed":315,"power":22,"gap":0.34,"cd":14,"radius":510,"duration":1.8,"color":"ff702e","icon":2,"sound":"fire","tip":"火球命中爆炸，侧跃洒下火星"},
	{"id":"little","name":"妹妹","weapon":"圆月弯刀","skill":"月影风暴","hp":90,"speed":365,"power":19,"gap":0.29,"cd":9,"radius":540,"duration":1.5,"color":"68ffd1","icon":3,"sound":"moonblade","tip":"月牙穿透追兵，侧翻掀起风浪"}
]
const ENEMIES := {
	"walker":["小僵尸",68,105,10],
	"runner":["飞毛腿",54,165,10],
	"pot":["铁锅怪",132,98,14],
	"orange":["橘子怪",72,92,12],
	"drum":["鼓手",96,97,9],
	"door":["木门怪",120,94,14],
	"frog":["青蛙怪",72,122,12],
	"boss":["大脚怪",2570,143,24]
}
const BRIDGES := [[1112,264,104,24],[1084,393,88,13],[1110,521,98,23],[1050,681,102,24]]
const RIVER := [[1070,0],[1056,69],[1085,137],[1095,207],[1112,264],[1087,324],[1084,393],[1114,459],[1110,521],[1111,577],[1090,625],[1050,681],[1005,744],[1003,816],[1044,882],[1091,934],[1095,1024]]
const RUINS := [Vector2(-352,105),Vector2(26,-181),Vector2(350,85)]

static func world(x: float, y: float) -> Vector2:
	return Vector2(x,y) * SCALE

static func zone(id: int) -> Vector2:
	var row: Array = ZONES[id]
	return world(row[1],row[2])

static func door(id: int) -> Vector2:
	var row: Array = HOUSES[id]
	return world(row[1],row[2])

static func orchard_start() -> Vector2:
	return door(0)+Vector2(-356,114)

static func nearest_zone(pos: Vector2) -> int:
	var best := 0
	var distance := INF
	for i in ZONES.size():
		var d := pos.distance_squared_to(zone(i))
		if d < distance:
			distance = d
			best = i
	return best

static func river_x(y: float) -> float:
	for i in range(1,RIVER.size()):
		var a: Array = RIVER[i-1]
		var b: Array = RIVER[i]
		if y <= b[1]:
			return lerpf(a[0],b[0],inverse_lerp(a[1],b[1],y))
	return 1095.0

static func river_half(y: float) -> float:
	return 26.0 + sin(y*0.06)*3.8 + sin(y*0.025)*3.5

static func cooldown(hero: Dictionary, lights: Array) -> int:
	return hero.cd - (2 if lights.has(5) else 0)

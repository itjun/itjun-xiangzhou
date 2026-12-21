extends RefCounted

const Tale := preload("res://game/expedition/tale.gd")
const C := Tale.C
# 下标随存档固定。守在垃圾旁的怪群与街面共用同一完成记录。
const POINTS := [
	["废纸堆",67,754,"pack0"],["烂木箱",207,716],["废纸堆",306,575],
	["杂物袋",131,350,"pack6"],["烂木箱",356,175],["废纸堆",602,214],
	["破彩旗",866,352],["杂物袋",946,203,"pack12"],["烂木箱",1330,218],
	["杂物袋",1337,465],["破彩旗",1400,710],["废纸堆",597,720],["烂木箱",789,866],
	["路灯",165,773],["水泵",250,542],["路牌",184,311],["路灯",490,210],
	["护栏",920,363],["水泵",1266,440],["路灯",1310,766],
	["石灯",1198,142],["石灯",1242,188],["石灯",1309,160],
	["推车",0,0],["门闩",0,0],
	["扶果筐",156,691],["挂彩灯",288,454],["递工具",457,154],["挂彩灯",740,196],
	["递工具",1274,505],["挂彩灯",1374,779],["扶果筐",679,807]
]

static func places(town, story: int) -> Array:
	var list := []
	for i in POINTS.size():
		var row: Array=POINTS[i]
		var at := C.world(row[1],row[2])
		if i in [23,24]:
			at=town.movable["cart" if i==23 else "latch"]+Vector2(0,75)
		var open := Tale.accessible(story,at)
		list.append({"index":i,"at":town.ground(at) if open else at,"open":open,"name":row[0],
			"guard":row[3] if row.size()>3 else "","kind":"清理" if i<13 else ("修复" if i<25 else "帮忙")})
	return list

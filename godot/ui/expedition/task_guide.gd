extends RefCounted

# 旋转的指针和屏幕边上的小旗共用当前任务的落脚点。对白、带路和选卡不改方向。
const Arena := preload("res://ui/expedition/arena.gd")
const Run := Arena.Run
const COMPASS := Rect2(320,15,157,80)
const BEARINGS := ["正东","东南","正南","西南","正西","西北","正北","东北"]
const DIRECTIONS := ["右边","右下方","下方","左下方","左边","左上方","上方","右上方"]
const BRASS := Color("ffcf69")
const CREAM := Color("fff5c9")
const WOOD := Color("653820")
const DARK := Color("133935")
var origin := Vector2.ZERO
var target := Vector2.ZERO
var label := ""
var arrival := ""
var sector := 0
var stations := []

func update(run: Run) -> void:
	label=""
	arrival=""
	stations.clear()
	match run.phase:
		"walk":
			origin=run.outside
			target=run.destination()
			label=run.active_site().name
			if run.tale and not run.tale.points.is_empty():
				label=Run.Tale.TRAILS[run.plan.activity][run.tale.trail_step(run.plan.activity)]
			if run.tale and run.plan.is_station:
				label=run.active_site().name
				for site in run.sites:
					stations.append((site.at-origin).normalized())
			if run.can_help():
				arrival="动手做"
			elif run.turn.is_finite():
				target=run.turn
			elif run.is_working():
				arrival="动手做"
			elif run.plan.room>=0:
				var near := run.nearby()
				if near.get("id")=="door" and near.index==run.plan.room:
					arrival="进屋" if run.card_sets.is_empty() else "选本领"
			elif not run.card_sets.is_empty() and Run.Field.area_distance(origin,target)<=Run.REACH and run.town.can_see(origin,target,Run.Town.BODY):
				arrival="选本领"
		"inside":
			origin=run.position_inside
			if run.has_errand(run.room_id):
				target=run.inside_goal()
				label=run.house_item(run.room_id)
				if run.can_interact_inside():
					arrival="动手做" if run.has_story_job() else "拿取"
			else:
				target=run.room.front
				label="正门"
				if run.nearby().get("id")=="front":
					arrival="出门"
		"fight":
			var b := run.battle
			origin=b.hero.pos
			if b.is_cleared and not b.can_finish():
				target=b.field.goal
				label=b.plan.objective()
			elif run.plan.is_tower and not b.is_failed and not b.is_defended and not b.field.in_ring(origin):
				target=b.field.post
				label="守住哨塔"
	if label!="":
		# 与屏幕上人物和目标的连线一致。室外和室内都已投影到斜俯视画面。
		sector=posmod(roundi((target-origin).angle()*4.0/PI),8)

func dial(view: Arena, is_hot: bool) -> void:
	var c := Vector2(362,55)
	view.draw_circle(c,35,Color("0d2727"),true,-1,true)
	view.draw_circle(c,33,CREAM if is_hot else BRASS,false,2.5,true)
	view.draw_circle(c,29,Color("24534b"),true,-1,true)
	for i in 8:
		var d := Vector2.from_angle(i*PI/4)
		view.draw_line(c+d*26,c+d*29,CREAM,2.0,true)
	for direction in stations:
		view.draw_circle(c+direction*32,4.0,BRASS)
	if arrival.is_empty():
		# 两面色的铜箭头，箭尖朝向任务，尾部内凹。
		view.draw_set_transform(c,(target-origin).angle())
		var tip := Vector2(26,0)
		var notch := Vector2(-7,0)
		var top := Vector2(-19,-16)
		var bottom := Vector2(-19,16)
		view.draw_polyline(PackedVector2Array([tip,top,notch,bottom,tip]),Color("092925"),6,true)
		view.draw_colored_polygon(PackedVector2Array([tip,top,notch]),CREAM)
		view.draw_colored_polygon(PackedVector2Array([tip,notch,bottom]),Color("ffae38"))
		view.draw_polyline(PackedVector2Array([tip,top,notch,bottom,tip]),BRASS,1.6,true)
		view.draw_set_transform(Vector2.ZERO)
		view.text(BEARINGS[sector],433,51,23,BRASS)
		view.text(DIRECTIONS[sector],433,76,17,CREAM)
	else:
		_flag(view,c+Vector2(-7,22))
		view.text("已到",433,51,22,BRASS)
		view.text(arrival,433,76,17,CREAM)
	view.draw_line(Vector2(477,29),Vector2(477,81),Color("d9ce9566"),1.5,true)

func _flag(view: Arena, p: Vector2) -> void:
	view.draw_set_transform(p)
	view.draw_line(Vector2.ZERO,Vector2(0,-41),WOOD,6,true)
	view.draw_line(Vector2(-1,0),Vector2(-1,-41),BRASS,2.5,true)
	var points := PackedVector2Array([Vector2(1,-38),Vector2(25,-35),Vector2(18,-26),Vector2(25,-17),Vector2(1,-20)])
	view.draw_colored_polygon(points,Color("f9af35"))
	points.append(points[0])
	view.draw_polyline(points,WOOD,3.3,true)
	view.draw_polyline(PackedVector2Array([Vector2(2,-36),Vector2(21,-34),Vector2(16,-27)]),CREAM,2.3,true)
	view.draw_circle(Vector2(0,-42),4.5,WOOD)
	view.draw_circle(Vector2(0,-42),3,CREAM)
	view.draw_set_transform(Vector2.ZERO)

# 远处的小旗沿着人到任务的方向停在画面边缘。可操作区域须避开血条、按键和下方的奖励。
func edge_position(start: Vector2, end: Vector2, safe: Rect2) -> Vector2:
	var a := start.clamp(safe.position,safe.end)
	var d := end-a
	var t := 1.0
	if not is_zero_approx(d.x):
		t=minf(t,((safe.end.x if d.x>0 else safe.position.x)-a.x)/d.x)
	if not is_zero_approx(d.y):
		t=minf(t,((safe.end.y if d.y>0 else safe.position.y)-a.y)/d.y)
	return a+d*t

func marker(view: Arena, street: Arena, bottom: float, is_hot: bool) -> Rect2:
	var from := street.position+origin*street.scale
	var to := street.position+target*street.scale
	var safe := Rect2(18,112,1308,bottom-112)
	if safe.grow(-28).has_point(to):
		if arrival!="" or view.run.phase=="fight":
			return Rect2()
		# 脚边的小旗给门口、道具和伙伴让位，保留原来的点击区。
		var p := to+Vector2(54 if to.x<1240 else -78,5)
		p.y=clampf(p.y,165,bottom-8)
		# 正门的文字贴着地面，留出门牌的位置。
		if view.run.phase!="inside" or view.run.has_errand(view.run.room_id):
			view.draw_set_transform(to,0,Run.Field.PLANE)
			view.draw_arc(Vector2.ZERO,33,0,TAU,48,WOOD,5,true)
			view.draw_arc(Vector2.ZERO,33,0,TAU,48,BRASS,3,true)
			view.draw_set_transform(Vector2.ZERO)
		view.draw_circle(p,6,Color("5231169a"))
		_flag(view,p)
		return Rect2(p-Vector2(12,52),Vector2(47,58))
	var size := Vector2(view.art.width(label,20)+68,54)
	var bounds := Rect2(safe.position+size*0.5,safe.size-size)
	if view.run.kit.shield>0 and to.x<320:
		bounds.position.y+=35
		bounds.size.y-=35
	var center := edge_position(from,to,bounds)
	var rect := Rect2((center-size*0.5).round(),size)
	view.box(rect,Color("275c4f") if is_hot else DARK,18,CREAM if is_hot else BRASS,2)
	_flag(view,rect.position+Vector2(16,49))
	view.text(label,rect.position.x+51,rect.position.y+34,20,CREAM,false)
	return rect

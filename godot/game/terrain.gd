extends RefCounted

# 每个物体只按脚底占地。分桶查询精确碰撞，寻路网格仅用于绕障。
const BUCKET := 384.0
const BODY := Vector2(17,12)
var bounds: Rect2
var solids := {}
var visuals := {}
var nav := AStarGrid2D.new()
var cell: Vector2
var obstacles: Array[Rect2] = []
var area_id := -1
var gates := {}
var channels := {}

func start(size: Vector2, step: Vector2) -> void:
	bounds = Rect2(Vector2.ZERO, size)
	cell = step
	nav.cell_size = step
	nav.offset = step / 2.0
	nav.region = Rect2i(Vector2i.ZERO, Vector2i((size / step).ceil()))
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()

func _key(p: Vector2) -> Vector2i:
	return Vector2i((p / BUCKET).floor())

func _add(table: Dictionary, box: Rect2, item) -> void:
	var first := _key(box.position)
	var last := _key(box.end)
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var key := Vector2i(x,y)
			if not table.has(key):
				table[key] = []
			table[key].append(item)

func obstacle(rect: Rect2) -> void:
	obstacles.append(rect)
	_add(solids,rect.grow(42),rect)
	var padding := BODY + Vector2(3,3)
	var begin := Vector2i(((rect.position - padding) / cell - Vector2.ONE*0.5).ceil())
	var end := Vector2i(((rect.end + padding) / cell - Vector2.ONE*0.5).floor())
	var cells := Rect2i(begin,end-begin+Vector2i.ONE).intersection(nav.region)
	if cells.has_area():
		nav.fill_solid_region(cells)

# 开闸时只重算门口的网格，不会抹掉和门重叠的墙角。
func set_gate(key: String, box: Rect2, is_closed: bool) -> void:
	if gates.has(key)==is_closed:
		return
	if is_closed:
		gates[key]=box
		obstacle(box)
		return
	var old: Rect2 = gates[key]
	gates.erase(key)
	obstacles.erase(old)
	var start_key := _key(old.position-Vector2(42,42))
	var end_key := _key(old.end+Vector2(42,42))
	for x in range(start_key.x,end_key.x+1):
		for y in range(start_key.y,end_key.y+1):
			solids[Vector2i(x,y)].erase(old)
	var padding := BODY+Vector2(3,3)
	var first := Vector2i(((old.position-padding)/cell).floor())
	var last := Vector2i(((old.end+padding)/cell).floor())
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var tile := Vector2i(x,y)
			if nav.is_in_boundsv(tile):
				nav.set_point_solid(tile,not free_at(nav.get_point_position(tile),padding))

func prop(atlas: String, frame: int, anchor: Vector2, width: float, footprint: Vector2 = Vector2.ZERO, is_ground := false, is_shadow := true, tint := Color.WHITE) -> Dictionary:
	var depth := anchor.y
	if is_ground:
		depth -= 30000.0
	var item := {"art":atlas,"index":frame,"pos":anchor,"width":width,"depth":depth,"shadow":is_shadow,"tint":tint}
	_add(visuals, Rect2(anchor,Vector2.ZERO), item)
	if footprint.x > 0:
		obstacle(Rect2(anchor - Vector2(footprint.x/2,footprint.y),footprint))
	return item

func visible(camera: Vector2, screen: Vector2) -> Array:
	var left := _key(camera - Vector2(500,60))
	var right := _key(camera + screen + Vector2(500,860))
	var items := []
	for x in range(left.x,right.x+1):
		for y in range(left.y,right.y+1):
			var k := Vector2i(x,y)
			if not visuals.has(k):
				continue
			for thing in visuals[k]:
				var p: Vector2 = thing.pos - camera
				var w: float = thing.width
				if p.x >= -w*0.55 and p.x <= screen.x + w*0.55 and p.y >= -35 and p.y < screen.y+w*2.2:
					items.append(thing)
	return items

func free_at(p: Vector2, padding: Vector2 = BODY) -> bool:
	if p.x < padding.x or p.y < padding.y or p.x >= bounds.size.x-padding.x or p.y >= bounds.size.y-padding.y:
		return false
	var k := _key(p)
	if solids.has(k):
		for r: Rect2 in solids[k]:
			if p.x+padding.x >= r.position.x and p.x-padding.x <= r.end.x and p.y+padding.y >= r.position.y and p.y-padding.y <= r.end.y:
				return false
	return true

func clear_box(box: Rect2) -> bool:
	var first := _key(box.position)
	var last := _key(box.end)
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var k := Vector2i(x,y)
			if solids.has(k):
				for r: Rect2 in solids[k]:
					if box.intersects(r):
						return false
	return true

func can_see(a: Vector2, b: Vector2, margin := Vector2.ZERO, is_jump := false) -> bool:
	var low := a.min(b) - margin
	var high := a.max(b) + margin
	var normal := (b-a).orthogonal()
	var absolute := normal.abs()
	var first := _key(a.min(b))
	var last := _key(a.max(b))
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var k := Vector2i(x,y)
			if not solids.has(k):
				continue
			for r: Rect2 in solids[k]:
				if r.position.x > high.x or r.position.y > high.y or r.end.x < low.x or r.end.y < low.y:
					continue
				if is_jump and channels.has(r):
					continue
				# 矩形横纵投影和线段法向投影都重叠才会被挡住。
				if absf((r.get_center()-a).dot(normal)) <= (r.size*0.5+margin).dot(absolute):
					return false
	return true

# 红线冲刺只能向前，到墙为止。普通走路仍可贴墙滑动。
func ray_end(pos: Vector2, delta: Vector2) -> Vector2:
	var steps := maxi(1,ceili(delta.length()/8.0))
	var stride := delta/float(steps)
	for j in steps:
		if not free_at(pos+stride):
			break
		pos+=stride
	return pos

func slide(pos: Vector2, delta: Vector2) -> Vector2:
	var steps := maxi(1,ceili(delta.length()/14.0))
	var move := delta / float(steps)
	for j in steps:
		if free_at(pos+move):
			pos += move
		else:
			if move.x != 0.0 and free_at(pos+Vector2(move.x,0)):
				pos.x += move.x
			if move.y != 0.0 and free_at(pos+Vector2(0,move.y)):
				pos.y += move.y
	return pos

func _reachable_tile(p: Vector2, tile: Vector2i, needs_sight: bool) -> bool:
	if not nav.is_in_boundsv(tile) or nav.is_point_solid(tile):
		return false
	return not needs_sight or can_see(p,nav.get_point_position(tile),BODY)

func closest_tile(p: Vector2, needs_sight := false) -> Vector2i:
	var origin := Vector2i((p/cell).floor())
	if _reachable_tile(p,origin,needs_sight):
		return origin
	for ring in range(1,26):
		var best := Vector2i(-1,-1)
		var distance := INF
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				if absi(x) != ring and absi(y) != ring:
					continue
				var tile := origin + Vector2i(x,y)
				if _reachable_tile(p,tile,needs_sight):
					var d := p.distance_squared_to(nav.get_point_position(tile))
					if d < distance:
						best = tile
						distance = d
		if best.x >= 0:
			return best
	return Vector2i(-1,-1)

func safe(p: Vector2) -> Vector2:
	var tile := closest_tile(p)
	if tile.x < 0:
		return Vector2.INF
	return nav.get_point_position(tile)

# 桥栏与货车之间偶尔只容得下脚，整条缝里没有网格中心。沿边走出缝再转向，
# 两段都检查脚底碰撞，不能把角色吸到桥栏另一侧。
func _corner_to_grid(foot: Vector2) -> Vector2:
	var origin := Vector2i((foot/cell).floor())
	for distance in range(1,26):
		for axis: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var center := (Vector2(origin+axis*distance)+Vector2.ONE*0.5)*cell
			var corner := Vector2(center.x,foot.y) if axis.x else Vector2(foot.x,center.y)
			if not free_at(corner) or not can_see(foot,corner,BODY):
				continue
			for side in range(-2,3):
				var tile := origin+axis*distance+Vector2i(-axis.y,axis.x)*side
				if _reachable_tile(corner,tile,true):
					return corner
	return Vector2.INF

func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var start_tile := closest_tile(a,free_at(a))
	var end_tile := closest_tile(b,free_at(b))
	var entry := Vector2.INF
	var exit_corner := Vector2.INF
	if start_tile.x<0 and free_at(a):
		entry=_corner_to_grid(a)
		if entry.is_finite():
			start_tile=closest_tile(entry,true)
	if end_tile.x<0 and free_at(b):
		exit_corner=_corner_to_grid(b)
		if exit_corner.is_finite():
			end_tile=closest_tile(exit_corner,true)
	if start_tile.x < 0 or end_tile.x < 0:
		return PackedVector2Array()
	var points := nav.get_point_path(start_tile,end_tile)
	if points.is_empty():
		return points
	if entry.is_finite():
		points.insert(0,entry)
	if exit_corner.is_finite():
		points.append(exit_corner)
	if free_at(b) and can_see(points[-1], b, BODY):
		points.append(b)
	return points

# 沿最远的可见路径点转弯，避免僵尸沿网格逐格抖动。
func ahead(p: Vector2, points: PackedVector2Array, limit := 10) -> Vector2:
	for j in range(mini(limit,points.size()-1),-1,-1):
		if can_see(p,points[j],BODY):
			return points[j]
	return p

# 走到下一个可见拐点时，略过的旧格子也要一起丢掉，免得角色来回追它们。
func steer(foot: Vector2, route: PackedVector2Array) -> Vector2:
	while not route.is_empty() and foot.distance_to(route[0])<0.05:
		route.remove_at(0)
	for j in range(mini(12,route.size()-1),-1,-1):
		if j>0 and foot.distance_squared_to(route[j])>480.0*480.0:
			continue
		var clearance := BODY+Vector2.ONE if j>0 else BODY
		if not can_see(foot,route[j],clearance):
			continue
		for i in j:
			route.remove_at(0)
		return route[0]-foot
	route.clear()
	return Vector2.ZERO

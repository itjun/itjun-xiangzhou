extends SceneTree

# 离线制片用独立视口和固定的帧时间，窗口大小和实际渲染耗时都不改变影片。
const Film := preload("res://ui/story_film.gd")
const SIZE := Vector2i(1792,1008)
const FPS := 30

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<3:
		quit(2)
		return
	var folder := args[0]
	var clip: Dictionary=Film.CLIPS[int(args[1])]
	var metadata := FileAccess.open(folder.path_join(clip.name+".json"),FileAccess.WRITE)
	metadata.store_string(JSON.stringify(clip.merged({"width":SIZE.x,"height":SIZE.y,"fps":FPS})))
	metadata.close()
	if args[2]=="metadata":
		print("Film ",clip.name," frames ",clip.seconds*FPS," 仅更新音轨")
		quit()
		return
	var is_proof := args[2]=="proof"
	var viewport := SubViewport.new()
	viewport.size=SIZE
	viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var stage = load("res://tests/film/"+clip.name+".gd").new()
	stage.assets=ProjectSettings.globalize_path("res://../docs/design/endings/plates")
	stage.duration=float(clip.seconds)
	viewport.add_child(stage)
	var file: FileAccess
	var frames := PackedInt32Array()
	if is_proof:
		for time in args.slice(3):
			frames.append(roundi(time.to_float()*FPS))
	else:
		file=FileAccess.open(folder.path_join(clip.name+".rgba"),FileAccess.WRITE)
		if not file:
			quit(2)
			return
		frames=range(clip.seconds*FPS)
	for i in frames:
		await process_frame
		stage.time=float(i)/FPS
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image and image.get_format()!=Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		if not image or image.get_size()!=SIZE:
			push_error("渲染格式不符")
			quit(2)
			return
		if is_proof:
			if image.save_jpg(folder.path_join("%s-%03d.jpg"%[clip.name,i]),0.97)!=OK:
				quit(2)
				return
		else:
			file.store_buffer(image.get_data())
			if file.get_error()!=OK:
				quit(2)
				return
	if file:
		file.close()
	print("Film ",clip.name," frames ",frames.size()," ",SIZE)
	quit()

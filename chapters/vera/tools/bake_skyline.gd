extends SceneTree
## Запускать с графическим рендерером. В кадр попадают только модели из города.
func _initialize() -> void:
	bake.call_deferred()


func bake() -> void:
	var city := preload("res://chapters/vera/vera.tscn").instantiate()
	var vp := SubViewport.new()
	vp.size = Vector2i(2048, 512)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18.0
	cam.position = Vector3(0, 9, 40)
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color.WHITE
	cam.environment.ambient_light_energy = 0.82
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, 32, 0)
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	vp.add_child(sun)
	var blocks := Node3D.new()
	vp.add_child(blocks)
	var normal := city.get_node("World/Buildings/N_22/Дом4_4/Visual/Model")
	var ruin := city.get_node("World/Buildings/N_50/Руина2_6/Visual/Model")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://chapters/vera/sky/blocks"))
	for row in 2:
		for i in 6:
			var broken := i == 1 + row or i == 5 - row
			var pivot := Node3D.new()
			pivot.position = Vector3(-30 + 12*i, 0, (i%3)*0.6)
			pivot.scale.y = [1.04,0.93,1.12,0.95,1.06,0.89][(i+row*3)%6]
			pivot.rotation.y = PI * ((i+row)%2)
			pivot.add_child((ruin if broken else normal).duplicate())
			blocks.add_child(pivot)
		preload("res://chapters/vera/scripts/two_sided.gd").apply(blocks)
		for frame in 4:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		print(img.get_used_rect())
		img.fix_alpha_edges()
		print("Bake ",row," ",img.save_png("res://chapters/vera/sky/blocks/row%d.png" % row))
		for child in blocks.get_children():
			child.free()
	city.free()
	quit()

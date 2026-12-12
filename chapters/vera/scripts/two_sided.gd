extends RefCounted
## Двусторонние материалы: изнанка полигонов (выбитые стены, мешки, шинели)
## рисуется, а не просвечивает насквозь.
##
## watch(level) включает это для всего, что уже стоит в сцене, и для всего,
## что появится позже (солдаты, патрули, обломки). Материалы общие, поэтому
## каждый правится один раз. Не трогаются контуры (CULL_FRONT), шейдерные
## материалы и прозрачные эффекты.


static func watch(level: Node) -> void:
	apply(level)
	var on_added := func(n: Node) -> void:
		if n is MeshInstance3D and level.is_ancestor_of(n):
			_mesh(n)
	level.get_tree().node_added.connect(on_added)
	level.tree_exiting.connect(func() -> void:
		level.get_tree().node_added.disconnect(on_added), CONNECT_ONE_SHOT)


static func apply(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		_mesh(mi)


static func _mesh(mi: MeshInstance3D) -> void:
	_mat(mi.material_override)
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		_mat(mi.get_surface_override_material(i))
		_mat(mi.mesh.surface_get_material(i))


static func _mat(m: Material) -> void:
	var b := m as BaseMaterial3D
	if b == null or b.cull_mode != BaseMaterial3D.CULL_BACK \
			or b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		return
	b.cull_mode = BaseMaterial3D.CULL_DISABLED

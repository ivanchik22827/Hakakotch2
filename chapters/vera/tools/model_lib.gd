extends RefCounted
## Загрузка готовых моделей из Artemiy/ для сборщика сцены.
## FBX-модели импортируются без текстур (Godot не находит ../textures),
## поэтому материал собирается вручную: Image_0 — цвет, Image_1 — ORM
## (G — шероховатость, B — металл), Image_2 — нормали.


## Текстура Image_<n>.png рядом с моделью: в textures/ (у модели в model/), в той же
## папке или в соседней textures/; допускается суффикс « (2)».
static func _find_tex(path: String, n: int) -> String:
	var d := path.get_base_dir()
	for dir in [d + "/", d + "/textures/", d.get_base_dir() + "/textures/"]:
		for suf in ["", " (2)"]:
			var f: String = dir + "Image_%d%s.png" % [n, suf]
			if ResourceLoader.exists(f):
				return f
	return ""


const WRAP_DIR := "res://chapters/vera/models/"


static func load_model(path: String, crop := {}) -> Node3D:
	if path.get_extension().to_lower() == "fbx" or not crop.is_empty():
		path = _wrapper(path, crop)
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	return ps.instantiate() as Node3D


## Для FBX делается сцена-обёртка res://chapters/vera/models/<имя>.tscn:
## модель + готовый материал. Правки внутри инстанса сохраняются в сцену, только
## если владелец узла — корень сцены, поэтому обёртка собирается отдельно.
static func _wrapper(path: String, crop := {}) -> String:
	var out := WRAP_DIR + path.get_file().get_basename() + ".tscn"
	if ResourceLoader.exists(out):
		return out
	var ps := load(path) as PackedScene
	if ps == null:
		return path
	var is_fbx := path.get_extension().to_lower() == "fbx"
	var m := StandardMaterial3D.new()
	if is_fbx:
		var alb := _find_tex(path, 0)
		if alb != "":
			m.albedo_texture = load(alb)
		var orm_p := _find_tex(path, 1)
		if orm_p != "":
			var orm = load(orm_p)
			m.metallic = 1.0
			m.metallic_texture = orm
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			m.roughness_texture = orm
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		var nrm := _find_tex(path, 2)
		if nrm != "":
			m.normal_enabled = true
			m.normal_texture = load(nrm)
	# Меши сохраняются отдельными .res и подключаются к собственным узлам:
	# так в обёртке нет вложенного инстанса и не возникает конфликтов имён.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WRAP_DIR))
	var base := path.get_file().get_basename()
	var root := Node3D.new()
	root.name = "Model"
	var inst := ps.instantiate() as Node3D
	var i := 0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var src := mi as MeshInstance3D
		if src.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = src
		while n != null and n != inst:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var mesh_path := "%s%s_%d.res" % [WRAP_DIR, base, i]
		var mesh_res: Mesh = src.mesh
		if not crop.is_empty():
			mesh_res = _crop_mesh(src.mesh, crop)
		ResourceSaver.save(mesh_res, mesh_path)
		var dst := MeshInstance3D.new()
		dst.name = "Mesh_%d" % i
		dst.mesh = load(mesh_path)
		dst.transform = xf
		if is_fbx:
			dst.material_override = m
		root.add_child(dst)
		dst.owner = root
		i += 1
	inst.free()
	var pk := PackedScene.new()
	pk.pack(root)
	ResourceSaver.save(pk, out)
	root.free()
	return out


## AABB модели в её собственных координатах (с учётом вложенных трансформов).
static func model_aabb(inst: Node3D) -> AABB:
	var have := false
	var res := AABB()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n != null and n != inst:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var ab := xf * m.mesh.get_aabb()
		res = ab if not have else res.merge(ab)
		have = true
	return res


## Оставить у меша только треугольники, центр которых попадает в долю габарита:
## crop = {"x": [0, 0.63], "z": [0.57, 1.0]} (доли AABB меша по осям).
static func _crop_mesh(src: Mesh, crop: Dictionary) -> ArrayMesh:
	var ab := src.get_aabb()
	var xr: Array = crop.get("x", [0.0, 1.0])
	var zr: Array = crop.get("z", [0.0, 1.0])
	var x0: float = ab.position.x + ab.size.x * xr[0]
	var x1: float = ab.position.x + ab.size.x * xr[1]
	var z0: float = ab.position.z + ab.size.z * zr[0]
	var z1: float = ab.position.z + ab.size.z * zr[1]
	var out := ArrayMesh.new()
	for sidx in src.get_surface_count():
		var arr := src.surface_get_arrays(sidx)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx = PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var c := (v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0
			if c.x >= x0 and c.x <= x1 and c.z >= z0 and c.z <= z1:
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		if keep.is_empty():
			continue
		# Оставить только используемые вершины, иначе габарит меша не уменьшится.
		var remap := {}
		var used: Array[int] = []
		var new_idx := PackedInt32Array()
		for i in keep:
			if not remap.has(i):
				remap[i] = used.size()
				used.append(i)
			new_idx.append(remap[i])
		var carr := []
		carr.resize(Mesh.ARRAY_MAX)
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if arr[k] == null or arr[k].size() == 0:
				continue
			var src_a = arr[k]
			var dst_a = src_a.duplicate()
			dst_a.resize(used.size())
			for j in used.size():
				dst_a[j] = src_a[used[j]]
			carr[k] = dst_a
		if arr[Mesh.ARRAY_TANGENT] != null and arr[Mesh.ARRAY_TANGENT].size() > 0:
			var ts: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
			var td := PackedFloat32Array()
			td.resize(used.size() * 4)
			for j in used.size():
				for q in 4:
					td[j * 4 + q] = ts[used[j] * 4 + q]
			carr[Mesh.ARRAY_TANGENT] = td
		carr[Mesh.ARRAY_INDEX] = new_idx
		arr = carr
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(sidx))
	return out

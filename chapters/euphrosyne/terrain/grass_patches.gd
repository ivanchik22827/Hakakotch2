@tool
extends Node3D

const RYE := preload("res://Models/UsingTSCN/Grass_many_другая.tscn")
const BLADES := preload("res://chapters/euphrosyne/terrain/grass_blades.tres")
const STEP := 0.13
const TILE := 8.0

func footprint(box: AABB) -> Rect2:
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)

func _ready() -> void:
	var ground := get_parent()
	var floor_mesh := ground.get_node("Grass") as MeshInstance3D
	var floor_box := floor_mesh.transform * floor_mesh.get_aabb()
	var village := ground.get_parent()
	var west := (village.get_node("NitColWest") as Node3D).position.x
	var east := (village.get_node("NitColEast") as Node3D).position.x
	var north := (village.get_node("NitColNorth") as Node3D).position.z
	var south := (village.get_node("NitColSouth") as Node3D).position.z
	# Leave room for the billboard width and its wind displacement.
	var inside := Rect2(west + 0.75, north + 0.75, east - west - 1.5, south - north - 1.5)
	var area := footprint(floor_box).intersection(inside)
	var exclusions: Array[Rect2] = []
	for label in ["Road", "SquareEarth", "CellPath", "CompoundPath", "SitePatch"]:
		var surface := ground.get_node(NodePath(label)) as MeshInstance3D
		exclusions.append(footprint(surface.transform * surface.get_aabb()).grow(0.18))
	var local_frame := global_transform.affine_inverse()
	for obj in ground.get_parent().get_parent().get_parent().find_children("*", "Node3D", true, false):
		if obj.scene_file_path != RYE.resource_path:
			continue
		for part in obj.find_children("*", "MeshInstance3D", true, false):
			var blade_mesh := part as MeshInstance3D
			exclusions.append(footprint(local_frame * blade_mesh.global_transform * blade_mesh.get_aabb()).grow(0.24))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.59, 0.23)
	quad.subdivide_depth = 1
	quad.material = BLADES
	var rng := RandomNumberGenerator.new()
	rng.seed = 471
	var slice_start := Time.get_ticks_usec()
	for row in ceili(area.size.y / TILE):
		for col in ceili(area.size.x / TILE):
			if not Engine.is_editor_hint() and Time.get_ticks_usec() - slice_start > 3500:
				await get_tree().process_frame
				slice_start = Time.get_ticks_usec()
			var corner := area.position + Vector2(col, row) * TILE
			var cell := Rect2(corner, Vector2(TILE, TILE)).intersection(area)
			var nearby: Array[Rect2] = []
			for rect in exclusions:
				if rect.intersects(cell):
					nearby.append(rect)
			var positions := PackedVector3Array()
			for j in ceili(cell.size.y / STEP):
				for i in ceili(cell.size.x / STEP):
					var point := corner + Vector2(i + rng.randf(), j + rng.randf()) * STEP
					if cell.has_point(point) and not _excluded(point, nearby):
						positions.append(Vector3(point.x - corner.x, floor_box.end.y - 0.007, point.y - corner.y))
			if positions.is_empty():
				continue
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = quad
			batch.instance_count = positions.size()
			for k in positions.size():
				batch.set_instance_transform(k, Transform3D(Basis.IDENTITY, positions[k]))
			var patch := MultiMeshInstance3D.new()
			patch.multimesh = batch
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.visibility_range_end = 38.0
			patch.visibility_range_end_margin = 8.0
			patch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			patch.position = Vector3(corner.x, 0, corner.y)
			add_child(patch)

func _excluded(point: Vector2, rectangles: Array[Rect2]) -> bool:
	for rect in rectangles:
		if rect.has_point(point):
			return true
	return false

extends SceneTree
## Fusiona las superficies del FBX en una malla con atlas, genera LODs, separa los
## brazos para primera persona y guarda las animaciones de piernas.
## Correr en un proyecto temporal con los FBX importados: -s bake_soldier.gd -- <salida>
const ATLAS := {"body": Rect2(0, 0, 0.5, 1), "head": Rect2(0.5, 0, 0.25, 0.5), "helmet": Rect2(0.75, 0, 0.25, 0.5), "equipment": Rect2(0.5, 0.5, 0.5, 0.5)}
var out := ""

func _init() -> void:
	out = OS.get_cmdline_user_args()[0]
	var root: Node = load("res://Military_Male_01.fbx").instantiate()
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = sk.find_children("*", "MeshInstance3D", true, false)[0]
	var skin := mi.skin
	var arm := {}
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i)) if skin.get_bind_name(i) != &"" else sk.get_bone_name(skin.get_bind_bone(i))
		for s in ["Clavicle", "UpperArm", "Forearm", "Hand", "Finger"]:
			if n.contains(s):
				arm[i] = true
	_save(mi.mesh, {}, out + "/body.res", true)
	_save(mi.mesh, arm, out + "/arms.res", false)
	ResourceSaver.save(skin, out + "/skin.res")
	# esqueleto limpio (sin expresiones faciales)
	var scene := Skeleton3D.new()
	scene.name = "Skeleton"
	for i in sk.get_bone_count():
		scene.add_bone(sk.get_bone_name(i))
		scene.set_bone_parent(i, sk.get_bone_parent(i))
		scene.set_bone_rest(i, sk.get_bone_rest(i))
	scene.reset_bone_poses()
	var ps := PackedScene.new()
	ps.pack(scene)
	ResourceSaver.save(ps, out + "/skeleton.scn", ResourceSaver.FLAG_COMPRESS)
	var lib := AnimationLibrary.new()
	for a in {"idle": "m_idle_neutral_01", "run": "m_run_neutral", "walk": "m_walk_neutral"}.keys():
		var f: String = {"idle": "m_idle_neutral_01", "run": "m_run_neutral", "walk": "m_walk_neutral"}[a]
		lib.add_animation(a, _anim("res://%s.max.fbx" % f, a, scene))
	ResourceSaver.save(lib, out + "/anims.res", ResourceSaver.FLAG_COMPRESS)
	quit()

func _anim(path: String, n: String, sk: Skeleton3D) -> Animation:
	var r: Node = load(path).instantiate()
	var ap: AnimationPlayer = r.find_children("*", "AnimationPlayer", true, false)[0]
	var src := ap.get_animation(ap.get_animation_list()[0])
	var a := Animation.new()
	a.length = minf(src.length, 4.0)
	a.loop_mode = Animation.LOOP_LINEAR
	for t in src.get_track_count():
		var p := src.track_get_path(t)
		var b := String(p.get_concatenated_subnames())
		var keep := false
		for s in ["Pelvis", "Thigh", "Calf", "Foot", "Toe"]:
			keep = keep or b.contains(s)
		keep = (keep or b == "Bip01") and not b.contains("Nub") and not b.contains("Footsteps")
		if not keep or sk.find_bone(b) < 0:
			continue
		var ty := src.track_get_type(t)
		if ty == Animation.TYPE_SCALE_3D or (ty == Animation.TYPE_POSITION_3D and b != "Bip01"):
			continue
		var k := a.add_track(ty)
		a.track_set_path(k, NodePath(".:" + b))
		for i in src.track_get_key_count(t):
			var at := src.track_get_key_time(t, i)
			if at > a.length:
				break
			var v = src.track_get_key_value(t, i)
			if ty == Animation.TYPE_POSITION_3D: # sin desplazamiento: lo mueve el juego
				v = Vector3(0, v.y, 0)
			a.track_insert_key(k, at, v)
	print(n, " ", src.length, " pistas ", a.get_track_count())
	return a

func _save(m: Mesh, only: Dictionary, path: String, lods: bool) -> void:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var T := PackedFloat32Array()
	var U := PackedVector2Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	for s in m.get_surface_count():
		var nm := m.surface_get_material(s).resource_name.trim_prefix("sm002_")
		if not ATLAS.has(nm):
			continue
		var r: Rect2 = ATLAS[nm]
		var a := m.surface_get_arrays(s)
		var base := V.size()
		V.append_array(a[Mesh.ARRAY_VERTEX])
		N.append_array(a[Mesh.ARRAY_NORMAL])
		T.append_array(a[Mesh.ARRAY_TANGENT])
		for uv in a[Mesh.ARRAY_TEX_UV]:
			U.append(r.position + Vector2(fposmod(uv.x, 1.0) if uv.x != 1.0 else 1.0, fposmod(uv.y, 1.0) if uv.y != 1.0 else 1.0) * r.size)
		var bw: int = a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size()
		assert(bw == 4)
		B.append_array(a[Mesh.ARRAY_BONES])
		W.append_array(a[Mesh.ARRAY_WEIGHTS])
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, idx.size(), 3):
			if not only.is_empty():
				var all := true
				for c in 3:
					var vi := idx[t + c]
					var sum := 0.0
					for j in 4:
						if only.has(a[Mesh.ARRAY_BONES][vi * 4 + j]):
							sum += a[Mesh.ARRAY_WEIGHTS][vi * 4 + j]
					all = all and sum > 0.6
				if not all or nm != "body":
					continue
			for c in 3:
				I.append(base + idx[t + c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TANGENT] = T
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_BONES] = B
	arr[Mesh.ARRAY_WEIGHTS] = W
	arr[Mesh.ARRAY_INDEX] = I
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.optimize_indices_for_cache()
	if not only.is_empty(): # descartar vértices sin usar
		st.deindex()
		st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	if lods:
		im.generate_lods(25, 60, [])
	var mesh := im.get_mesh()
	print(path.get_file(), " tris ", I.size() / 3, " verts ", mesh.surface_get_array_len(0), " lods ", im.get_surface_lod_count(0), " aabb ", mesh.get_aabb())
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)

extends Node3D

const STONE := Color(0.50, 0.52, 0.55)
const DARK := Color(0.32, 0.34, 0.38)
const ROOF := Color(0.22, 0.27, 0.36)
const SNOW := Color(0.66, 0.71, 0.83)
const ROCK := Color(0.36, 0.38, 0.43)
const WARM := Color(1.0, 0.70, 0.28)
const START := Vector3(0, 1, 750)

var player: CharacterBody3D
var cam: Camera3D
var move_id := -1
var look_id := -1
var move_start := Vector2.ZERO
var move := Vector2.ZERO
var fly := false
var mats := {}
var windows: Array = []
var merlons: Array = []

# pos is the centre of the bottom face
func _box(size: Vector3, pos: Vector3, c: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape := BoxShape3D.new()
	shape.size = size
	_solid(mesh, shape, pos + Vector3(0, size.y / 2, 0), c)

func _cyl(r: float, h: float, pos: Vector3, c: Color, top := -1.0) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r
	mesh.top_radius = r if top < 0 else top
	mesh.height = h
	mesh.radial_segments = 16
	mesh.rings = 1
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	_solid(mesh, shape, pos + Vector3(0, h / 2, 0), c)

func _wall(a: Vector3, b: Vector3, h: float) -> void:
	var d := b - a
	var size := Vector3(d.length(), h, 6)
	if abs(d.x) < 0.1:
		size = Vector3(6, h, d.length())
	_box(size, (a + b) / 2, STONE)
	var n := int(d.length() / 5)
	for i in n:
		merlons.append(Transform3D(Basis(), a + d * ((i + 0.5) / n) + Vector3(0, h + 1, 0)))

func _block(s: Vector3, p: Vector3) -> void:
	_box(s, p, STONE)
	_box(Vector3(s.x + 2, 1.5, s.z + 2), p + Vector3(0, s.y, 0), SNOW)
	for y in range(8, int(s.y) - 4, 10):
		for x in range(int(-s.x / 2) + 10, int(s.x / 2) - 8, 8):
			for side in [-1, 1]:
				windows.append(Transform3D(Basis(), p + Vector3(x, y, side * s.z / 2)))
		for z in range(int(-s.z / 2) + 10, int(s.z / 2) - 8, 8):
			for side in [-1, 1]:
				windows.append(Transform3D(Basis(Vector3.UP, PI / 2), p + Vector3(side * s.x / 2, y, z)))

func _player() -> void:
	player = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.height = 1.8
	cap.radius = 0.4
	cs.shape = cap
	cs.position.y = 0.9
	player.add_child(cs)
	cam = Camera3D.new()
	cam.position.y = 1.7
	cam.rotation.x = 0.2
	cam.far = 6000
	player.add_child(cam)
	var snow := CPUParticles3D.new()
	snow.amount = 600
	snow.lifetime = 6.0
	snow.preprocess = 6.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(30, 1, 30)
	snow.direction = Vector3.DOWN
	snow.spread = 15
	snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = 2.0
	snow.initial_velocity_max = 4.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = m
	snow.mesh = quad
	snow.position.y = 14
	player.add_child(snow)
	snowfall = snow
	player.position = START
	add_child(player)

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = "[ ПОЛЁТ ]"
	label.add_theme_font_size_override("font_size", 40)
	label.anchor_left = 1.0
	label.anchor_right = 1.0
	label.offset_left = -240
	label.offset_top = 30
	layer.add_child(label)
	var halls: Label = label.duplicate()
	halls.text = "[ ЗАЛЫ ]"
	halls.offset_top = 130
	layer.add_child(halls)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var view := get_viewport().get_visible_rect().size
		if e.pressed:
			if e.position.x > view.x - 260 and e.position.y < 120:
				fly = not fly
			elif e.position.x > view.x - 260 and e.position.y < 220:
				fly = false
				player.position = C + Vector3(0, 1, 72)
				player.velocity = Vector3.ZERO
				player.rotation.y = 0
				cam.rotation.x = 0.1
			elif e.position.x < view.x / 2:
				move_id = e.index
				move_start = e.position
			else:
				look_id = e.index
		else:
			if e.index == move_id:
				move_id = -1
				move = Vector2.ZERO
			if e.index == look_id:
				look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == move_id:
			move = ((e.position - move_start) / 80.0).limit_length(1.0)
		elif e.index == look_id:
			player.rotate_y(-e.relative.x * 0.005)
			cam.rotation.x = clamp(cam.rotation.x - e.relative.y * 0.005, -1.4, 1.4)

func _physics_process(delta: float) -> void:
	var dir := Vector3(move.x, 0, move.y)
	if fly:
		player.velocity = cam.global_transform.basis * dir * 120.0
	else:
		var v: Vector3 = player.transform.basis * dir * 14.0
		v.y = player.velocity.y - 20.0 * delta
		player.velocity = v
	player.move_and_slide()
	if player.position.y < -40:
		player.position = START
		player.velocity = Vector3.ZERO

const WOOD := Color(0.36, 0.22, 0.12)
const GOLD := Color(0.95, 0.72, 0.22)
const RED := Color(0.55, 0.07, 0.09)
const IRON := Color(0.6, 0.63, 0.68)
const PINE := Color(0.10, 0.22, 0.17)
const C := Vector3(0, 0, -20)

var prisms: Array = []
var trees: Array = []
var books: Array = []
var tints: Array = []
var brick: ImageTexture

func _solid(mesh: PrimitiveMesh, shape: Shape3D, pos: Vector3, c: Color) -> void:
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var cs := CollisionShape3D.new()
	mesh.material = _mat(c)
	mi.mesh = mesh
	var s := mesh.get_aabb().size.length()
	if s < 40:
		mi.visibility_range_end = s * 25
	cs.shape = shape
	body.position = pos
	body.add_child(mi)
	body.add_child(cs)
	add_child(body)

func _ring(w: float, d: float, h: float) -> void:
	_wall(Vector3(-w, 0, d), Vector3(-10, 0, d), h)
	_wall(Vector3(10, 0, d), Vector3(w, 0, d), h)
	_wall(Vector3(-w, 0, -d), Vector3(w, 0, -d), h)
	_wall(Vector3(-w, 0, -d), Vector3(-w, 0, d), h)
	_wall(Vector3(w, 0, -d), Vector3(w, 0, d), h)
	_box(Vector3(20, h - 16, 8), Vector3(0, 16, d), DARK)
	for x in range(int(-w) + 40, int(w) - 20, 40):
		if abs(x) > 30:
			_box(Vector3(4, h * 0.7, 10), Vector3(x, 0, d), DARK)
		_box(Vector3(4, h * 0.7, 10), Vector3(x, 0, -d), DARK)
	for x in [-18, 18]:
		_tower(Vector3(x, 0, d), 8, h * 1.7)
		_box(Vector3(5, 18, 0.3), Vector3(x, h * 0.5, d + 8.6), RED)

func _castle() -> void:
	_ring(500, 450, 36)
	_ring(230, 200, 44)
	for s in [-1, 1]:
		for z in [-450, -150, 150, 450]:
			_tower(Vector3(s * 500, 0, z), 18, 90 if abs(z) == 450 else 65)
		for x in [90, 300]:
			_tower(Vector3(s * x, 0, -450), 16, 80)
		_tower(Vector3(s * 250, 0, 450), 14, 70)
		for z in [-200, 0, 200]:
			_tower(Vector3(s * 230, 0, z), 14, 100)
	_tower(Vector3(0, 0, -200), 14, 80)
	for x in [-430, -360, -290, 290, 360, 430]:
		for z in [-360, -240, -120, 0, 120, 240, 360]:
			var h := randf_range(14, 40)
			_block(Vector3(34, h, 60), Vector3(x, 0, z))
			_roof(Vector3(38, 22, 64), Vector3(x, h + 1.5, z))
	var tiers := [[Vector3(116, 60, 150), 17.0], [Vector3(80, 55, 100), 77.0], [Vector3(50, 45, 60), 132.0]]
	for t in tiers:
		var s: Vector3 = t[0]
		var p := C + Vector3(0, t[1], 0)
		_block(s, p)
		_roof(Vector3(s.x * 0.7, 28, s.z), p + Vector3(0, s.y + 1.5, 0))
		for x in [-s.x / 2, s.x / 2]:
			for z in [-s.z / 2, s.z / 2]:
				_tower(p + Vector3(x, 0, z), s.x * 0.08, s.y + 20)
	_tower(C + Vector3(0, 177, 0), 16, 40)
	for i in 300:
		var side := 1 if i % 2 == 0 else -1
		trees.append(Transform3D(Basis(), Vector3(side * randf_range(40, 210), 7, randf_range(225, 430))))
		trees.append(Transform3D(Basis(), Vector3(side * randf_range(40, 250), 7, randf_range(-430, -230))))

func _world() -> void:
	_box(Vector3(1100, 80, 1000), Vector3(0, -80, 0), SNOW)
	_box(Vector3(500, 80, 200), Vector3(0, -80, 680), SNOW)
	_box(Vector3(18, 3, 84), Vector3(0, -3, 540), STONE)
	for x in [-9, 9]:
		_box(Vector3(1, 2, 84), Vector3(x, 0, 540), DARK)
	_box(Vector3(12, 77, 10), Vector3(0, -80, 540), DARK)
	_mountains()

func _mountains() -> void:
	var n := FastNoiseLite.new()
	n.frequency = 0.0022
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var quad := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in 100:
		for j in 100:
			for o in quad:
				var x: float = (i + o.x) * 60.0 - 3000.0
				var z: float = (j + o.y) * 60.0 - 3000.0
				var rise := clampf((Vector2(x, z).length() - 900.0) / 700.0, 0.0, 1.0)
				var k := rise * (0.6 + n.get_noise_2d(x, z) * 0.7)
				var y := -85.0 + maxf(k, 0.0) * 600.0
				st.set_color(SNOW if y > 230 else ROCK)
				st.add_vertex(Vector3(x, y, z))
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)

func _sky() -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.09, 0.13, 0.30)
	sm.sky_horizon_color = Color(0.85, 0.52, 0.45)
	sm.ground_horizon_color = sm.sky_horizon_color
	sm.ground_bottom_color = Color(0.2, 0.22, 0.32)
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.56, 0.8)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.5, 0.45, 0.58)
	env.fog_density = 0.00035
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	world_env = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-20, 40, 0)
	sun.light_color = Color(1.0, 0.70, 0.50)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 350
	add_child(sun)

func _roof(size: Vector3, p: Vector3) -> void:
	var mesh := PrismMesh.new()
	mesh.size = size
	mesh.material = _mat(ROOF)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = p + Vector3(0, size.y / 2, 0)
	add_child(mi)

func _glow(size: Vector3, p: Vector3, c: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(c, true)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = p
	mi.visibility_range_end = 300
	add_child(mi)

func _ball(r: float, p: Vector3, c: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2
	var shape := SphereShape3D.new()
	shape.radius = r
	_solid(mesh, shape, p, c)

func _sign(text: String, p: Vector3, yaw: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.015
	l.modulate = GOLD
	l.double_sided = false
	l.position = p
	l.rotation.y = yaw
	l.visibility_range_end = 150
	add_child(l)

func _door(a: Vector3, b: Vector3) -> void:
	var dir := (b - a).normalized()
	var m := (a + b) / 2
	_slab(a, m - dir * 5, 16.0, 0.0)
	_slab(m + dir * 5, b, 16.0, 0.0)
	_slab(m - dir * 5, m + dir * 5, 6.0, 10.0)

func _halls() -> void:
	for x in [-40, 0, 40]:
		for z in [-60, -20, 20, 60]:
			_box(Vector3(40, 0.04, 40), C + Vector3(x, 0, z), FLOOR)
			_box(Vector3(40, 1, 40), C + Vector3(x, 16, z), WOOD)
	_slab(C + Vector3(-60, 0, -80), C + Vector3(-60, 0, 80), 16, 0)
	_slab(C + Vector3(60, 0, -80), C + Vector3(60, 0, 80), 16, 0)
	_slab(C + Vector3(-60, 0, -80), C + Vector3(60, 0, -80), 16, 0)
	_slab(C + Vector3(-60, 0, 80), C + Vector3(-20, 0, 80), 16, 0)
	_slab(C + Vector3(20, 0, 80), C + Vector3(60, 0, 80), 16, 0)
	_door(C + Vector3(-20, 0, 80), C + Vector3(20, 0, 80))
	var names := ["Библиотека", "Пиршественный зал", "Оружейная", "Кузница", "Алхимия", "Сокровищница", "Зимний сад", "Покои"]
	for i in 8:
		var s := -1 if i < 4 else 1
		var z := -60 + (i % 4) * 40
		var o := C + Vector3(s * 40, 0, z)
		_door(C + Vector3(s * 20, 0, z - 20), C + Vector3(s * 20, 0, z + 20))
		if i % 4 > 0:
			_slab(C + Vector3(s * 20, 0, z - 20), C + Vector3(s * 60, 0, z - 20), 16, 0)
		_sign(names[i], C + Vector3(s * 19, 11.5, z), -s * PI / 2)
		_lamp(o + Vector3(0, 12, 0))
		for dz in [-7.5, 7.5]:
			_torch(C + Vector3(s * 18.8, 6, z + dz))
		if i in [0, 1, 7]:
			_box(Vector3(28, 0.07, 30), o, RED)
		for dz in [-10, 10]:
			_window(C + Vector3(s * 59.1, 8, z + dz), -s * PI / 2)
		_room(i, o)
	for z in range(-72, 80, 8):
		_box(Vector3(120, 0.7, 0.9), C + Vector3(0, 15.3, z), BEAM)
	_box(Vector3(10, 0.06, 150), C, RED)
	for z in [-40, 0, 40]:
		for x in [-14, 14]:
			_prop("column", C + Vector3(x, 0, z))
			_box(Vector3(0.3, 8, 3), C + Vector3(x * 0.88, 6, z), RED)
	for z in [-50, 30]:
		_lamp(C + Vector3(0, 12, z))
	for k in 3:
		_box(Vector3(18 - k * 3, 0.5, 12 - k * 3), C + Vector3(0, k * 0.5, -70), DARK)
	_box(Vector3(4, 2, 3), C + Vector3(0, 1.5, -71), GOLD)
	_box(Vector3(4, 7, 0.8), C + Vector3(0, 1.5, -73), GOLD)
	_sign("Тронный зал", C + Vector3(0, 11, -79), 0)

func _room(i: int, o: Vector3) -> void:
	match i:
		0:
			for z in [-13, -6, 6, 13]:
				_box(Vector3(24, 9, 1), o + Vector3(0, 0, z), WOOD)
				for y in [1.0, 3.2, 5.4, 7.6]:
					for k in 40:
						for side in [-0.6, 0.6]:
							books.append(Transform3D(Basis(), o + Vector3(-11.5 + k * 0.59, y, z + side)))
							tints.append(Color.from_hsv(randf(), 0.6, 0.6))
		1:
			for z in [-9, 9]:
				_table(o + Vector3(0, 0, z))
				_box(Vector3(24, 0.6, 1), o + Vector3(0, 0, z * 1.35), WOOD)
				for x in range(-10, 11, 4):
					_prop("goblet", o + Vector3(x, 1.2, z))
			_fire(o + Vector3(0, 0, -17))
			for x in [-15, -12, 12, 15]:
				_prop("barrel", o + Vector3(x, 0, 15))
		2:
			for x in range(-12, 13, 6):
				for z in [-14, 14]:
					_prop("knight", o + Vector3(x, 0, z))
					_box(Vector3(0.25, 4, 0.1), o + Vector3(x + 1.5, 0.5, z), IRON)
					_box(Vector3(1.2, 0.2, 0.2), o + Vector3(x + 1.5, 3.3, z), GOLD)
		3:
			_fire(o + Vector3(0, 0, -16))
			for x in [-10, 0, 10]:
				_prop("anvil", o + Vector3(x, 0, 0))
			_trough(o + Vector3(0, 0, 10))
		4:
			_box(Vector3(30, 0.3, 1.5), o + Vector3(0, 2, -17), WOOD)
			for x in [-10, 0, 10]:
				_prop("cauldron", o + Vector3(x, 0, 0))
				_glow(Vector3(3.4, 0.2, 3.4), o + Vector3(x, 2.6, 0), Color(0.2, 1.0, 0.4))
				for k in 6:
					_glow(Vector3(0.6, 1.2, 0.6), o + Vector3(x - 3 + k, 3, -17), Color.from_hsv(k / 6.0, 0.8, 0.9))
		5:
			for k in 12:
				var p := o + Vector3(randf_range(-15, 15), 0, randf_range(-15, 15))
				_heap(p, randf_range(1.2, 3.0))
			for x in [-8, 8]:
				_box(Vector3(4, 2, 2.5), o + Vector3(x, 0, -16), WOOD)
				_glow(Vector3.ONE, o + Vector3(x, 2.6, -16), Color(0.2, 0.7, 1.0))
		6:
			_box(Vector3(36, 0.05, 36), o, PINE)
			_cyl(6, 0.8, o, STONE)
			_glow(Vector3(7, 0.1, 7), o + Vector3(0, 0.85, 0), Color(0.2, 0.55, 0.9))
			for x in [-12, 12]:
				for z in [-12, 12]:
					_cyl(0.5, 1, o + Vector3(x, 0, z), WOOD)
					_cyl(3.5, 9, o + Vector3(x, 1, z), PINE, 0.0)
		7:
			_fire(o + Vector3(0, 0, -17))
			for x in [-10, 10]:
				_box(Vector3(6, 1.4, 9), o + Vector3(x, 0, -8), WOOD)
				_box(Vector3(5.6, 0.5, 8), o + Vector3(x, 1.4, -8), RED)
				_box(Vector3(5, 0.5, 2), o + Vector3(x, 1.9, -11), SNOW)
				for dx in [-2.8, 2.8]:
					for dz in [-4.3, 4.3]:
						_cyl(0.2, 6, o + Vector3(x + dx, 0, -8 + dz), GOLD)
				_box(Vector3(6, 0.4, 9), o + Vector3(x, 6, -8), RED)

const FRAME := Color(0.18, 0.17, 0.20)
const MARBLE := Color(0.86, 0.82, 0.78)
const FLOOR := Color(0.55, 0.44, 0.40)
const DARKIRON := Color(0.14, 0.14, 0.17)

var cache := {}
var tex := {}

func _ready() -> void:
	seed(7)
	_textures()
	_sky()
	_world()
	_castle()
	_halls()
	var frame := _st()
	var glass := _st()
	for z in [0.2, -0.2]:
		_poly(frame, _arch(1.05, 1.9), z)
		_poly(glass, _arch(0.72, 1.65), z * 1.6)
		_poly(frame, [Vector2(-0.07, -1.6), Vector2(-0.07, 1.9), Vector2(0.07, 1.9), Vector2(0.07, -1.6)], z * 1.9)
		_poly(frame, [Vector2(-0.72, 0.0), Vector2(-0.72, 0.14), Vector2(0.72, 0.14), Vector2(0.72, 0.0)], z * 1.9)
	var win := _mesh([[frame, FRAME]])
	_mat(FRAME).cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat(WARM, true).cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.set_material(_mat(WARM, true))
	glass.commit(win)
	_inst(win, windows, null)
	var mer := BoxMesh.new()
	mer.size = Vector3(2.2, 2.2, 2.2)
	_inst(mer, merlons, _mat(STONE))
	var leaf := _st()
	_lathe(leaf, [0.7, -7, 0.5, -5, 4.5, -5, 1.6, -0.5, 3.4, -0.5, 1.0, 3.5, 2.4, 3.5, 0, 8], 10)
	var cap := _st()
	_lathe(cap, [1.25, 3.9, 0, 8.15], 10)
	_inst(_mesh([[leaf, PINE], [cap, SNOW]]), trees, null)
	var book := BoxMesh.new()
	book.size = Vector3(0.5, 1.3, 0.9)
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	_inst(book, books, bm, tints)
	var coin := CylinderMesh.new()
	coin.top_radius = 0.32
	coin.bottom_radius = 0.32
	coin.height = 0.08
	coin.radial_segments = 8
	coin.rings = 0
	_inst(coin, coins, _mat(GOLD))
	_player()
	_ui()

func _textures() -> void:
	for kind in ["brick", "roof", "wood", "marble"]:
		var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
		img.fill(Color(0.35, 0.35, 0.35))
		match kind:
			"brick":
				for row in 8:
					for col in 5:
						var v := randf_range(0.72, 0.98)
						img.fill_rect(Rect2i(col * 64 - (row % 2) * 32 + 2, row * 32 + 2, 60, 28), Color(v, v, v))
			"roof":
				for row in 8:
					for col in 9:
						var v := randf_range(0.8, 1.0)
						for y in 30:
							var k := v * (0.55 + y / 66.0)
							img.fill_rect(Rect2i(col * 32 - (row % 2) * 16 + 1, row * 32 + y, 30, 1), Color(k, k, k))
			"wood":
				for col in 8:
					var v := randf_range(0.65, 0.95)
					img.fill_rect(Rect2i(col * 32 + 1, 0, 30, 256), Color(v, v, v))
					for g in 6:
						img.fill_rect(Rect2i(col * 32 + randi_range(3, 28), 0, 1, 256), Color(v, v, v) * 0.75)
			"marble":
				for cx in 2:
					for cy in 2:
						var v := 0.95 if (cx + cy) % 2 == 0 else 0.55
						img.fill_rect(Rect2i(cx * 128 + 1, cy * 128 + 1, 126, 126), Color(v, v, v))
				for i in 24:
					var q := Vector2i(randi() % 256, randi() % 256)
					for j in 60:
						q += Vector2i(1, randi_range(-1, 1))
						img.set_pixel(q.x % 256, posmod(q.y, 256), Color(0.75, 0.75, 0.75))
		for i in 4000:
			var x := randi() % 256
			var y := randi() % 256
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.12))
		var n: Image = img.duplicate()
		n.bump_map_to_normal_map(3.0)
		img.generate_mipmaps()
		n.generate_mipmaps()
		tex[kind] = [ImageTexture.create_from_image(img), ImageTexture.create_from_image(n)]

func _mat(c: Color, glow := false) -> StandardMaterial3D:
	var key := str(c) + str(glow)
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.5
	var kinds := {STONE: ["brick", 0.125], DARK: ["brick", 0.125], ROOF: ["roof", 0.25], WOOD: ["wood", 0.25], FLOOR: ["marble", 0.125], INNER: ["brick", 0.2], BEAM: ["wood", 0.5]}
	if not glow and kinds.has(c):
		var t: Array = tex[kinds[c][0]]
		m.albedo_texture = t[0]
		m.normal_enabled = true
		m.normal_texture = t[1]
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * kinds[c][1]
	if c == GOLD or c == IRON:
		m.metallic = 0.5
		m.roughness = 0.3
	if c == GOLD and not glow:
		m.emission_enabled = true
		m.emission = Color(0.22, 0.13, 0.02)
	mats[key] = m
	return m

func _inst(mesh: Mesh, list: Array, m: Material, colors: Array = []) -> void:
	if m:
		(mesh as PrimitiveMesh).material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)

func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

# prof: radius, height pairs from bottom to top
func _lathe(st: SurfaceTool, prof: Array, seg := 24, off := Vector3.ZERO) -> void:
	for i in range(0, prof.size() - 2, 2):
		var a := Vector2(prof[i], prof[i + 1])
		var b := Vector2(prof[i + 2], prof[i + 3])
		var n := Vector2(b.y - a.y, a.x - b.x).normalized()
		for k in seg:
			for q in [[a, k], [b, k], [b, k + 1], [a, k], [b, k + 1], [a, k + 1]]:
				var p: Vector2 = q[0]
				var t: float = TAU * q[1] / seg
				st.set_normal(Vector3(sin(t) * n.x, n.y, cos(t) * n.x))
				st.add_vertex(off + Vector3(sin(t) * p.x, p.y, cos(t) * p.x))

func _mesh(parts: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for part in parts:
		part[0].set_material(_mat(part[1]))
		part[0].commit(m)
	return m

func _place(mesh: Mesh, pos: Vector3, far := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.visibility_range_end = far
	add_child(mi)

func _col(r: float, h: float, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	body.position = pos + Vector3(0, h / 2, 0)
	body.add_child(cs)
	add_child(body)

func _tower(p: Vector3, r: float, h: float) -> void:
	var key := str(r) + "/" + str(h)
	if not cache.has(key):
		var stone := _st()
		var dark := _st()
		var roof := _st()
		var gold := _st()
		var t := h + 3
		_lathe(stone, [r * 1.35, 0, r, h * 0.1, r, h - r * 0.7, r * 1.35, h, r * 1.35, t, r, t])
		_lathe(dark, [r, h * 0.5, r * 1.12, h * 0.5 + 0.8, r, h * 0.5 + 1.8])
		_lathe(roof, [r * 1.12, t, r * 0.72, t + r * 1.1, r * 0.36, t + r * 2.6, 0, t + r * 4.2])
		_lathe(gold, [0.25, t + r * 3.7, r * 0.16, t + r * 4.2, 0.1, t + r * 4.5, 0, t + r * 5.0], 8)
		for k in 4:
			var a := k * PI / 2
			var off := Vector3(sin(a) * r, h - r * 1.8, cos(a) * r)
			_lathe(stone, [0, 0, r * 0.3, r * 0.7, r * 0.3, r * 2.2], 12, off)
			_lathe(roof, [r * 0.42, r * 2.2, r * 0.18, r * 3.0, 0, r * 4.1], 12, off)
		cache[key] = _mesh([[stone, STONE], [dark, DARK], [roof, ROOF], [gold, GOLD]])
	_place(cache[key], p)
	_col(r, h, p)
	var s := r * 0.08
	for k in 16:
		var a := TAU * k / 16
		var basis_a := Basis(Vector3.UP, a)
		var out := Vector3(sin(a), 0, cos(a))
		merlons.append(Transform3D(basis_a.scaled(Vector3.ONE * s), p + out * r * 1.28 + Vector3(0, h + 3 + s, 0)))
		merlons.append(Transform3D(basis_a.scaled(Vector3.ONE * s * 0.6), p + out * r * 1.18 + Vector3(0, h - s, 0)))
	for k in 4:
		var w := k * PI / 2 + PI / 4
		for y in range(8, int(h - r * 2), 10):
			windows.append(Transform3D(Basis(Vector3.UP, w), p + Vector3(sin(w) * r, y, cos(w) * r)))

func _prop(kind: String, p: Vector3) -> void:
	if not cache.has(kind):
		var a := _st()
		var b := _st()
		var c1 := IRON
		var c2 := GOLD
		match kind:
			"column":
				c1 = MARBLE
				_lathe(a, [2.1, 0, 2.1, 0.6, 1.5, 1.2, 1.2, 1.5, 1.0, 13.5, 1.4, 14, 2.1, 15.2, 2.1, 16])
				_lathe(b, [1.2, 1.5, 1.4, 1.8, 1.2, 2.1])
				_lathe(b, [1.0, 12.9, 1.25, 13.2, 1.0, 13.5])
			"knight":
				c2 = RED
				for x in [-0.35, 0.35]:
					_lathe(a, [0.28, 0, 0.2, 0.3, 0.3, 1.5, 0.1, 1.6], 10, Vector3(x, 0, 0))
					_lathe(a, [0, 2.6, 0.45, 2.9, 0, 3.2], 8, Vector3(x * 2.4, 0, 0))
				_lathe(a, [0.6, 1.5, 0.5, 2.1, 0.85, 3.0, 0.3, 3.35, 0.3, 3.45, 0.5, 3.7, 0.45, 4.2, 0, 4.6], 12)
				_lathe(b, [0.55, 1.45, 0.68, 1.6, 0.53, 1.8], 12)
				_lathe(b, [0.05, 4.5, 0.2, 5.0, 0, 5.4], 8)
			"cauldron":
				c1 = DARKIRON
				_lathe(a, [1.0, 0, 2.0, 0.5, 2.4, 1.4, 1.9, 2.3, 2.3, 2.7, 2.0, 2.7])
			"barrel":
				c1 = WOOD
				c2 = DARKIRON
				_lathe(a, [0.8, 0, 1.05, 0.9, 0.8, 1.8, 0, 1.8], 16)
				for y in [0.25, 1.4]:
					_lathe(b, [0.95, y, 1.04, y + 0.08, 0.95, y + 0.16], 16)
			"anvil":
				c1 = DARKIRON
				_lathe(a, [1.0, 0, 0.5, 0.4, 0.45, 1.0, 1.1, 1.4, 1.2, 1.9, 0, 1.9], 8)
			"goblet":
				c1 = GOLD
				_lathe(a, [0.3, 0, 0.08, 0.08, 0.08, 0.4, 0.3, 0.6, 0.35, 0.95], 10)
		var parts := [[a, c1]]
		if kind in ["column", "knight", "barrel"]:
			parts.append([b, c2])
		cache[kind] = _mesh(parts)
	_place(cache[kind], p, 220.0)
	var radii := {"column": 1.6, "knight": 0.8, "cauldron": 2.3, "barrel": 1.1}
	if radii.has(kind):
		_col(radii[kind], 3.0, p)

func _poly(st: SurfaceTool, pts: Array, z: float) -> void:
	for i in range(1, pts.size() - 1):
		for p in [pts[0], pts[i], pts[i + 1]]:
			st.set_normal(Vector3(0, 0, signf(z)))
			st.set_uv(Vector2(p.x * 0.25 + 0.5, 0.5 - p.y * 0.14))
			st.add_vertex(Vector3(p.x, p.y, z))

func _arch(w: float, h: float) -> Array:
	return [Vector2(-w, -h), Vector2(-w, h * 0.4), Vector2(-w * 0.7, h * 0.85), Vector2(0, h * 1.25), Vector2(w * 0.7, h * 0.85), Vector2(w, h * 0.4), Vector2(w, -h)]

func _lamp(p: Vector3) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color(1.0, 0.7, 0.4)
	l.light_energy = 2.4
	l.omni_range = 30
	add_child(l)
	var ring := TorusMesh.new()
	ring.inner_radius = 2.4
	ring.outer_radius = 2.8
	ring.material = _mat(GOLD)
	_place(ring, p + Vector3(0, 1, 0), 220.0)
	for k in 8:
		var a := TAU * k / 8
		_glow(Vector3(0.2, 0.8, 0.2), p + Vector3(sin(a) * 2.6, 1.6, cos(a) * 2.6), WARM)
	_box(Vector3(0.15, 3, 0.15), p + Vector3(0, 1, 0), IRON)

const INNER := Color(0.72, 0.58, 0.45)
const BEAM := Color(0.24, 0.14, 0.08)

var snowfall: CPUParticles3D
var world_env: Environment
var flames: Array = []
var coins: Array = []

func _process(_d: float) -> void:
	var q := player.position - C
	var inside := absf(q.x) < 60 and absf(q.z) < 80 and q.y < 16
	snowfall.visible = not inside
	world_env.ambient_light_color = Color(0.9, 0.68, 0.5) if inside else Color(0.5, 0.56, 0.8)
	var t := Time.get_ticks_msec() * 0.001
	for i in flames.size():
		flames[i].light_energy = 2.0 + sin(t * 11.0 + i) * 0.3 + sin(t * 23.0 + i * 3) * 0.2

func _dot() -> Texture2D:
	if not cache.has("dot"):
		var g := Gradient.new()
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		cache["dot"] = t
	return cache["dot"]

func _flame(p: Vector3, w: float, size := 1.0, lit := false) -> void:
	var f := CPUParticles3D.new()
	f.amount = 40 if lit else 14
	f.lifetime = 0.8
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	f.emission_box_extents = Vector3(w, 0.1, 0.2)
	f.direction = Vector3.UP
	f.spread = 10.0
	f.gravity = Vector3(0, 1.5, 0)
	f.initial_velocity_min = 0.6 * size
	f.initial_velocity_max = 1.8 * size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.1))
	f.scale_amount_curve = curve
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.8, 0.3), Color(0.9, 0.15, 0.0, 0.0)])
	f.color_ramp = g
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 1.3) * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _dot()
	quad.material = m
	f.mesh = quad
	f.position = p
	f.visibility_range_end = 150
	add_child(f)
	if lit:
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, 1.5, 1.5)
		l.light_color = Color(1.0, 0.55, 0.2)
		l.omni_range = 18
		add_child(l)
		flames.append(l)

func _fire(p: Vector3) -> void:
	for x in [-3.6, 3.6]:
		_box(Vector3(2, 4.5, 2.4), p + Vector3(x, 0, 0), DARK)
	_box(Vector3(10, 0.8, 3), p + Vector3(0, 4.5, 0), MARBLE)
	_box(Vector3(6, 9, 1.4), p + Vector3(0, 5.3, -0.5), INNER)
	_box(Vector3(5.2, 4.5, 0.2), p + Vector3(0, 0, -1), DARKIRON)
	for k in 3:
		_box(Vector3(3.6 - k * 0.5, 0.4, 0.4), p + Vector3(k * 0.2, 0.1 + k * 0.15, -0.4 + k * 0.4), BEAM)
	_flame(p + Vector3(0, 0.9, 0.1), 1.6, 1.3, true)

func _torch(p: Vector3) -> void:
	_box(Vector3(0.25, 1.4, 0.25), p, BEAM)
	_box(Vector3(0.5, 0.2, 0.5), p + Vector3(0, 1.3, 0), GOLD)
	_flame(p + Vector3(0, 1.7, 0), 0.08, 0.6)

func _trough(p: Vector3) -> void:
	for z in [-2.2, 2.2]:
		_box(Vector3(21, 0.9, 0.6), p + Vector3(0, 0, z), DARK)
	for x in [-10.5, 10.5]:
		_box(Vector3(0.6, 0.9, 4), p + Vector3(x, 0, 0), DARK)
	_glow(Vector3(20.4, 0.1, 3.8), p + Vector3(0, 0.5, 0), Color(0.9, 0.25, 0.02))
	for x in range(-8, 9, 4):
		_flame(p + Vector3(x, 0.8, 0), 1.2, 0.8)

func _table(p: Vector3) -> void:
	_box(Vector3(24, 0.3, 3.4), p + Vector3(0, 0.9, 0), WOOD)
	for x in [-11, 0, 11]:
		_box(Vector3(0.5, 0.9, 2.4), p + Vector3(x, 0, 0), BEAM)
	for x in [-8, 0, 8]:
		_box(Vector3(0.2, 0.8, 0.2), p + Vector3(x, 1.2, 0), MARBLE)
		_flame(p + Vector3(x, 2.2, 0), 0.02, 0.3)

func _heap(p: Vector3, r: float) -> void:
	for i in int(r * r * 45):
		var a := randf() * TAU
		var d := sqrt(randf()) * r
		var tilt := Vector3(randf_range(-0.5, 0.5), a, randf_range(-0.5, 0.5))
		var off := Vector3(cos(a) * d, (1.0 - d / r) * r * 0.6 + randf() * 0.15, sin(a) * d)
		coins.append(Transform3D(Basis.from_euler(tilt), p + off))

func _stained() -> StandardMaterial3D:
	var img := Image.create(64, 128, false, Image.FORMAT_RGB8)
	var cols := [Color(0.8, 0.15, 0.2), Color(0.15, 0.35, 0.85), Color(0.95, 0.7, 0.2), Color(0.15, 0.6, 0.35), Color(0.5, 0.2, 0.6)]
	for y in 128:
		for x in 64:
			var u := int((x + y) / 12)
			var v := int((x - y + 132) / 12)
			var lead := (x + y) % 12 == 0 or (x - y + 132) % 12 == 0
			img.set_pixel(x, y, Color.BLACK if lead else cols[(u * 7 + v * 3) % 5])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _window(p: Vector3, yaw: float) -> void:
	if not cache.has("stained"):
		var frame := _st()
		var glass := _st()
		_poly(frame, _arch(2.4, 3.5), 0.02)
		_poly(glass, _arch(2.0, 3.1), 0.08)
		for x in [-0.7, 0.7]:
			_poly(frame, [Vector2(x - 0.08, -3.1), Vector2(x - 0.08, 3.2), Vector2(x + 0.08, 3.2), Vector2(x + 0.08, -3.1)], 0.12)
		var mesh := _mesh([[frame, DARKIRON]])
		glass.set_material(_stained())
		glass.commit(mesh)
		cache["stained"] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = cache["stained"]
	mi.position = p
	mi.rotation.y = yaw
	add_child(mi)

func _slab(a: Vector3, b: Vector3, h: float, y: float) -> void:
	var d := (b - a).abs()
	var w := maxf(d.x, 1.5)
	var l := maxf(d.z, 1.5)
	var p := (a + b) / 2 + Vector3(0, y, 0)
	_box(Vector3(w, h, l), p, INNER)
	if y == 0.0:
		_box(Vector3(w + 0.2, 3, l + 0.2), p, WOOD)
		_box(Vector3(w + 0.35, 0.2, l + 0.35), p + Vector3(0, 3, 0), GOLD)

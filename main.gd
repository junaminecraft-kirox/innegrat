extends Node3D

const STONE := Color(0.50, 0.52, 0.55)
const DARK := Color(0.32, 0.34, 0.38)
const ROOF := Color(0.22, 0.27, 0.36)
const SNOW := Color(0.90, 0.93, 0.98)
const ROCK := Color(0.36, 0.38, 0.43)
const WARM := Color(1.0, 0.70, 0.28)
const START := Vector3(0, 1, 430)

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

func _ready() -> void:
	seed(7)
	_sky()
	_world()
	_castle()
	_multi(windows, Vector3(1.4, 3.2, 0.3), _mat(WARM, true))
	_multi(merlons, Vector3(2.2, 2.2, 2.2), _mat(STONE))
	_player()
	_ui()

func _mat(c: Color, glow := false) -> StandardMaterial3D:
	var key := str(c) + str(glow)
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.5
	if c == STONE or c == DARK or c == ROCK:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.frequency = 0.05
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(0.7, 0.7, 0.7), Color.WHITE])
		var tex := NoiseTexture2D.new()
		tex.noise = noise
		tex.seamless = true
		tex.color_ramp = ramp
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.1, 0.1, 0.1)
	mats[key] = m
	return m

func _solid(mesh: PrimitiveMesh, shape: Shape3D, pos: Vector3, c: Color) -> void:
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var cs := CollisionShape3D.new()
	mesh.material = _mat(c)
	mi.mesh = mesh
	cs.shape = shape
	body.position = pos
	body.add_child(mi)
	body.add_child(cs)
	add_child(body)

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

func _tower(p: Vector3, r: float, h: float) -> void:
	_cyl(r, h, p, STONE)
	_cyl(r * 1.25, 3.0, p + Vector3(0, h, 0), DARK)
	_cyl(r * 1.2, r * 3.0, p + Vector3(0, h + 3, 0), ROOF, 0.0)
	_cyl(r * 0.46, r * 1.1, p + Vector3(0, h + 3 + r * 1.92, 0), SNOW, 0.0)
	for y in range(8, int(h) - 4, 10):
		for k in 4:
			var a := k * PI / 2 + PI / 4
			var off := Vector3(sin(a) * r, y, cos(a) * r)
			windows.append(Transform3D(Basis(Vector3.UP, a), p + off))

func _wall(a: Vector3, b: Vector3, h: float) -> void:
	var d := b - a
	var size := Vector3(d.length(), h, 6)
	if abs(d.x) < 0.1:
		size = Vector3(6, h, d.length())
	_box(size, (a + b) / 2, STONE)
	var n := int(d.length() / 5)
	for i in n:
		merlons.append(Transform3D(Basis(), a + d * ((i + 0.5) / n) + Vector3(0, h + 1, 0)))

func _ring(w: float, d: float, h: float) -> void:
	_wall(Vector3(-w, 0, d), Vector3(-10, 0, d), h)
	_wall(Vector3(10, 0, d), Vector3(w, 0, d), h)
	_wall(Vector3(-w, 0, -d), Vector3(w, 0, -d), h)
	_wall(Vector3(-w, 0, -d), Vector3(-w, 0, d), h)
	_wall(Vector3(w, 0, -d), Vector3(w, 0, d), h)
	_box(Vector3(20, h - 16, 6), Vector3(0, 16, d), DARK)

func _castle() -> void:
	_ring(220, 200, 24)
	for x in [-220, 220]:
		for z in [-200, 200]:
			_tower(Vector3(x, 0, z), 14, 55)
		for z in [-67, 67]:
			_tower(Vector3(x, 0, z), 10, 40)
	for x in [-110, 110]:
		_tower(Vector3(x, 0, 200), 10, 40)
	_tower(Vector3(0, 0, -200), 12, 48)
	for x in [-16, 16]:
		_tower(Vector3(x, 0, 200), 9, 45)

	_ring(100, 90, 32)
	for x in [-100, 100]:
		for z in [-90, 90]:
			_tower(Vector3(x, 0, z), 10, 65)
		_tower(Vector3(x, 0, 0), 8, 55)
	_tower(Vector3(0, 0, -90), 8, 55)
	for x in [-16, 16]:
		_tower(Vector3(x, 0, 90), 7, 55)

	var c := Vector3(0, 0, -10)
	var tiers := [[Vector3(90, 45, 80), 0.0, 7.0], [Vector3(64, 35, 56), 45.0, 5.0], [Vector3(40, 30, 36), 80.0, 4.0]]
	for t in tiers:
		var s: Vector3 = t[0]
		var base: float = t[1]
		_block(s, c + Vector3(0, base, 0))
		for x in [-s.x / 2, s.x / 2]:
			for z in [-s.z / 2, s.z / 2]:
				_tower(c + Vector3(x, base, z), t[2], s.y + 12)
	_tower(c + Vector3(0, 110, 0), 12, 10)
	_box(Vector3(10, 14, 1), c + Vector3(0, 0, 40.3), Color(0.25, 0.15, 0.10))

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

func _world() -> void:
	_box(Vector3(600, 80, 500), Vector3(0, -80, 0), SNOW)
	_box(Vector3(600, 80, 200), Vector3(0, -80, 430), SNOW)
	_box(Vector3(14, 3, 84), Vector3(0, -3, 290), STONE)
	for x in [-7, 7]:
		_box(Vector3(1, 1.5, 84), Vector3(x, 0, 290), DARK)
	for z in [270, 310]:
		_box(Vector3(10, 77, 8), Vector3(0, -80, z), DARK)
	for i in 22:
		var a := TAU * i / 22
		var p := Vector3(cos(a) * 620, -80, sin(a) * 620 + 60)
		var r := randf_range(130, 220)
		var h := randf_range(190, 380)
		_cyl(r, h, p, ROCK, 0.0)
		_cyl(r * 0.36, h * 0.36, p + Vector3(0, h * 0.65, 0), SNOW, 0.0)

func _multi(list: Array, size: Vector3, m: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)

func _sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.53, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.68, 0.85)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = env.background_color
	env.fog_density = 0.0012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 35, 0)
	sun.light_color = Color(1.0, 0.86, 0.70)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 300
	add_child(sun)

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
	cam.far = 1500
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
	quad.material = m
	snow.mesh = quad
	snow.position.y = 14
	player.add_child(snow)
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

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var view := get_viewport().get_visible_rect().size
		if e.pressed:
			if e.position.x > view.x - 260 and e.position.y < 120:
				fly = not fly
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
		player.velocity = cam.global_transform.basis * dir * 50.0
	else:
		var v: Vector3 = player.transform.basis * dir * 10.0
		v.y = player.velocity.y - 20.0 * delta
		player.velocity = v
	player.move_and_slide()
	if player.position.y < -40:
		player.position = START
		player.velocity = Vector3.ZERO

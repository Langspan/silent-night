## Renders the house and cast from fixed cameras for visual review, and bakes the indirect light.
## Run windowed: godot --path . -s tools/look_house.gd -- out_dir [bake] [shot shot ...]
extends SceneTree

const SHOTS := {
	"living": [Vector3(5.3, 1.6, 9.4), Vector3(0.6, 0.9, 6.0)],
	"hearth": [Vector3(3.2, 1.5, 5.2), Vector3(0.0, 0.8, 7.3)],
	"hall": [Vector3(7.7, 1.6, 9.6), Vector3(7.2, 1.3, 2.0)],
	"kitchen": [Vector3(9.2, 1.6, 4.9), Vector3(13.0, 0.8, 1.0)],
	"dining": [Vector3(9.1, 1.6, 9.4), Vector3(12.6, 0.8, 6.6)],
	"den": [Vector3(5.5, 1.6, 3.5), Vector3(1.4, 0.8, 0.8)],
	"master": [Vector3(5.4, 4.6, 9.4), Vector3(1.4, 3.7, 5.0)],
	"front": [Vector3(4.2, 1.7, 21.0), Vector3(7.6, 3.2, 8.0)],
	"north": [Vector3(3.0, 1.7, -8.5), Vector3(9.0, 3.0, 0.0)],
	"elf": [Vector3(7.9, 1.62, 6.75), Vector3(7.55, 1.35, 8.3)],
	"captor": [Vector3(2.7, 1.6, 7.7), Vector3(3.7, 1.3, 8.9)],
	"santa": [Vector3(0.9, 4.5, 2.6), Vector3(2.7, 3.8, 1.7)],
	"santa_side": [Vector3(2.4, 4.4, 3.5), Vector3(2.7, 3.7, 1.7)],
	"quitter": [Vector3(10.6, 1.6, 4.0), Vector3(9.5, 1.2, 2.6)],
	"captor_side": [Vector3(3.6, 1.55, 7.2), Vector3(3.8, 1.3, 8.9)],
	"sleigh": [Vector3(6.3, 1.62, 20.4), Vector3(7.3, 0.7, 26.8)],
	"sleigh_side": [Vector3(9.6, 1.4, 24.2), Vector3(7.3, 0.7, 26.8)],
	"sleigh_far": [Vector3(7.3, 1.62, 13.5), Vector3(7.3, 0.9, 26.8)],
	"chimney_top": [Vector3(3.2, 9.4, 11.5), Vector3(-0.5, 7.6, 7.0)],
	"elf_front": [Vector3(6.6, 1.6, 7.6), Vector3(7.5, 1.35, 8.4)],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	for i: int in 40:
		await process_frame
	root.msaa_3d = Viewport.MSAA_2X
	var house := House.new()
	root.add_child(house)
	house.build(FloorPlan.load_plan())
	if args.has("bake"):
		house.gi.bake()
		DirAccess.make_dir_recursive_absolute("res://assets/gi")
		ResourceSaver.save(house.gi.data, House.GI_PATH, ResourceSaver.FLAG_COMPRESS)
	_cast(SoldierBody.Role.ELF, Vector3(7.5, 0, 8.4), 200.0)
	_cast(SoldierBody.Role.CAPTOR, Vector3(3.6, 0, 8.9), 120.0)
	var spot: Dictionary = house.plan.raw["hostage_rooms"][0]
	house.light_hostage(spot)
	var chair := House.prop_model("woodenchair_01", Vector3(0.66, 1.75, 0.6))
	var santa := SoldierBody.create(SoldierBody.Role.SANTA, 0)
	santa.poser.sit = 1.0
	santa.wrists_tied = true
	santa.position = FloorPlan.vec(spot["pos"])
	santa.rotation.y = deg_to_rad(float(spot["yaw"]))
	root.add_child(santa)
	santa.add_child(chair)
	chair.rotation.y = PI
	_cast(SoldierBody.Role.CAPTOR, Vector3(4.6, 3, 2.9), 60.0)
	var quitter := SoldierBody.create(SoldierBody.Role.CAPTOR, 2)
	quitter.position = Vector3(9.5, 0, 2.6)
	quitter.rotation.y = deg_to_rad(-120.0)
	root.add_child(quitter)
	quitter.poser.let_go.connect(func(_v: Vector3) -> void: _put_away(quitter))
	quitter.give_up()
	var camera := Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.03
	root.add_child(camera)
	camera.make_current()
	var wanted := Array(args.slice(1))
	wanted.erase("bake")
	for shot: String in SHOTS:
		if not wanted.is_empty() and not wanted.has(shot):
			continue
		var view: Array = SHOTS[shot]
		camera.position = view[0]
		camera.look_at(view[1])
		for i: int in 14:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [out, shot])
	quit()


func _put_away(body: SoldierBody) -> void:
	body.weapon.queue_free()
	body.weapon = null


func _cast(role: SoldierBody.Role, at: Vector3, yaw: float) -> void:
	var body := SoldierBody.create(role, 1)
	body.position = at
	body.rotation.y = deg_to_rad(yaw)
	root.add_child(body)

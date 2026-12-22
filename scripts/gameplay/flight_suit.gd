## Closed climbing sleeves replace the open-backed rifle cuffs during free look.
class_name FlightSuit
extends RefCounted

const SECTIONS := 28
const STEPS := 66
const CUFF := Vector3(-.115997, -.031044, -.123532)
const CUFF_CENTER := Vector3(.351, -.518, .026)


static func arm(parent: Node3D, right: bool) -> MeshInstance3D:
	var wrist := Vector3(.342, -.537, .009) if right else Vector3(-.237, -.15, -.236)
	var elbow := Vector3(.398, -.37, .19) if right else Vector3(-.369, -.414, -.105)
	var shoulder := Vector3(.172, -.292, .211) if right else Vector3(-.18, -.288, .197)
	var profile := Curve3D.new()
	profile.add_point(wrist)
	var turn := wrist.direction_to(shoulder) * .116
	profile.add_point(elbow, -turn, turn)
	profile.add_point(shoulder)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := profile.get_baked_length()
	var outward := Vector3.RIGHT
	for row: int in STEPS + 1:
		var t := row / float(STEPS)
		var at := profile.sample_baked(length * t)
		var axis := (
			(profile.sample_baked(length * t + .008) - profile.sample_baked(length * t - .008))
			. normalized()
		)
		var up := outward.cross(axis).normalized()
		outward = axis.cross(up).normalized()
		var radius := lerpf(.045, .063, smoothstep(0, .34, t)) + .016 * smoothstep(.55, .87, t)
		radius *= smoothstep(-.01, .041, t) * (1. - smoothstep(.873, 1., t))
		for j: int in SECTIONS:
			var a := j * TAU / SECTIONS
			var dir := outward * cos(a) + up * sin(a)
			var fold := sin(t * 81. + sin(a * 3 + t * 13.) * 2.6) + .61 * cos(t * 144. - a * 2.)
			var seam := .0018 if j % 14 == 0 else 0.
			var band := row in [6, 7, 8, 9] or row in [43, 44, 45, 46, 47]
			var color := Color("979d9f") if not band else Color("263630")
			if row == 7 or row == 46:
				color = Color("893022")
			cloth.set_color(color.srgb_to_linear() * (.89 + fold * .068))
			var weave := smoothstep(0, .045, t) * (1. - smoothstep(.85, .995, t))
			var ripple := (fold * .0024 + seam) * weave
			cloth.add_vertex(at + dir * (radius + ripple + (.003 if band else 0.)))
			if row:
				var k := row * SECTIONS + j
				var other := row * SECTIONS + (j + 1) % SECTIONS
				for index: int in [k, other, k - SECTIONS, k - SECTIONS, other, other - SECTIONS]:
					cloth.add_index(index)
	cloth.generate_normals()
	var sleeve := MeshInstance3D.new()
	sleeve.name = "BrakeSleeve" if right else "GuideSleeve"
	sleeve.mesh = cloth.commit()
	var fabric := ShaderMaterial.new()
	fabric.shader = preload("res://scripts/gameplay/lacquer.gdshader")
	sleeve.material_override = fabric
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sleeve)
	return sleeve


static func harness(parent: Node3D) -> void:
	var p := Workshop.new()
	var grey := Color("666e69")
	var dark := Color("242927")
	p.lathe(Vector3(0, -483, 170), Vector3(429, 370, 252), Color("222b2e"))
	p.box(Vector3(0, -470, 73), Vector3(298, 311, 105), Color("213632"))
	p.box(Vector3(0, -353, 40), Vector3(186, 9, 58), Workshop.GREEN)
	p.box(Vector3(0, -335, 42), Vector3(188, 7, 52), Color("142c27"))
	for i: int in 5:
		var x := i * 33 - 66
		p.box(Vector3(x, -331, 42), Vector3(19, 3, 19), Workshop.BRASS, Vector3(0, .785, 0))
		p.box(Vector3(x, -329, 42), Vector3(12, 3, 12), Workshop.RED, Vector3(0, .785, 0))
	p.box(Vector3(0, -360, 42), Vector3(203, 41, 68), grey)
	p.box(Vector3(0, -361, 5), Vector3(196, 37, 13), dark)
	for i: int in 3:
		var x := (i - 1) * 73
		p.box(Vector3(x, -557, -7), Vector3(67, 127, 81), Color("354441"))
		p.box(Vector3(x, -498, -9), Vector3(53, 19, 77), dark)
		p.box(Vector3(x, -522, -51), Vector3(66, 42, 8), Color("1e2b27"))
		p.box(Vector3(x, -497, -9), Vector3(17, 29, 94), Color("37453d"))
	for k: int in 3:
		p.box(Vector3(0, -383 - k * 39, 10), Vector3(205, 23, 25), dark)
	p.lathe(Vector3(0, -676, 51), Vector3(457, 119, 353), dark)
	p.box(Vector3(0, -663, -113), Vector3(122, 72, 33), grey)
	for s: int in [-1, 1]:
		p.ball(Vector3(s * 132, -813, -49), Vector3(219, 438, 211), grey, Vector3(.73, 0, s * .22))
		p.ball(Vector3(s * 171, -982, -192), Vector3(190, 220, 174), dark)
		p.lathe(
			Vector3(s * 171, -1136, -157), Vector3(162, 362, 171), grey, Vector3(-.2, 0, 0), 1.08
		)
		p.ball(Vector3(s * 180, -1359, -224), Vector3(164, 176, 300), dark)
		p.lathe(Vector3(s * 145, -831, -55), Vector3(227, 62, 216), dark, Vector3(.73, 0, s * .22))
		p.box(Vector3(s * 138, -463, 42), Vector3(53, 390, 41), dark, Vector3(.41, 0, -s * .19))
		p.box(Vector3(s * 140, -461, 20), Vector3(61, 47, 19), grey, Vector3(.41, 0, -s * .19))
		p.box(Vector3(s * 162, -321, 179), Vector3(63, 81, 172), dark, Vector3(.22, 0, -s * .09))
		p.box(Vector3(s * 161, -296, 123), Vector3(61, 23, 34), grey)
		p.box(
			Vector3(s * 164, -968, -273), Vector3(112, 112, 43), Color("39494b"), Vector3(.26, 0, 0)
		)
		for k: int in 3:
			p.box(Vector3(s * 164, -935 - k * 22, -296), Vector3(88, 8, 9), dark)
		p.box(Vector3(s * 180, -1351, -292), Vector3(146, 56, 155), dark, Vector3(.23, 0, 0))
	p.finish(parent).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

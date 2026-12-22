## A wind-up drummer, a parcel and a blown-glass ornament from the same workbench.
class_name ToyDesign
extends RefCounted

const W := preload("res://scripts/gameplay/workshop.gd")
const GLASS_RADIUS := .0405
const BOOT_CENTER := Vector3(0, -.125, .014)
const BOOT_RADII := Vector3(.0235, .018, .0405)
const GOLD := W.BRASS
const RED := W.RED
const WHITE := W.IVORY
const INK := W.BLACK


static func drummer(parent: Node3D) -> void:
	var p := W.new()
	p.lathe(Vector3(0, 197, 0), Vector3(105, 123, 84), RED, Vector3.ZERO, 1.2)
	p.lathe(Vector3(0, 152, 0), Vector3(118, 22, 96), INK)
	p.box(Vector3(0, 152, 49), Vector3(42, 24, 8), GOLD)
	p.lathe(Vector3(0, 257, 0), Vector3(85, 20, 84), W.GREEN)
	p.lathe(Vector3(0, 266, 0), Vector3(93, 6, 86), GOLD)
	for y: int in range(3):
		p.box(Vector3(0, 198 + y * 19, 46), Vector3(70, 6, 5), WHITE)
		for side: int in [-1, 1]:
			p.ball(Vector3(side * 32, 198 + y * 19, 46), Vector3.ONE * 12, GOLD)
	p.ball(Vector3(0, 313, 0), Vector3(130, 112, 126), Color("eda272"))
	p.ball(Vector3(0, 310, 63), Vector3(18, 24, 24), Color("e07149"))
	for s: int in [1, -1]:
		p.ball(Vector3(s * 25, 321, 58), Vector3(10, 18, 7), INK)
		p.ball(Vector3(s * 23, 325, 62), Vector3.ONE * 3.6, Color.WHITE)
		p.ball(Vector3(s * 39, 305, 50), Vector3(21, 19, 10), RED, Vector3(0, s * 0.66, 0))
		p.ball(Vector3(s * 16, 297, 62), Vector3(41, 13, 12), INK, Vector3(0, s * 0.23, s * 0.15))
		p.ball(Vector3(s * 25, 335, 53), Vector3(27, 6, 8), INK, Vector3(0, s * 0.38, 0.17 * s))
		p.lathe(Vector3(s * 76, 250, 0), Vector3(49, 15, 48), GOLD)
	p.lathe(Vector3(0, 386, 0), Vector3(140, 83, 133), W.GREEN, Vector3.ZERO, 1.09)
	p.lathe(Vector3(0, 350, 0), Vector3(140, 14, 146), INK)
	p.ball(Vector3(0, 345, 44), Vector3(142, 9, 97), INK)
	for y: int in [357, 418, 427]:
		p.lathe(Vector3(0, y, 0), Vector3(155, 5, 150), GOLD)
	p.box(Vector3(0, 387, 72), Vector3(32, 32, 8), GOLD, Vector3(0, 0, PI * 0.25))
	p.ball(Vector3(0, 387, 78), Vector3.ONE * 15, RED)
	p.ball(Vector3(0, 452, 12), Vector3(33, 63, 33), RED, Vector3(.23, 0, 0))
	p.lathe(Vector3(0, 172, 102), Vector3(148, 76, 148), W.GREEN)
	for y: int in [136, 208]:
		p.lathe(Vector3(0, y, 102), Vector3(155, 9, 155), GOLD)
	p.lathe(Vector3(0, 214, 102), Vector3(142, 4, 142), WHITE)
	for i: int in 14:
		var a := TAU * i / 14
		var stripe := Vector3(sin(a) * 75, 172, 102 + cos(a) * 75)
		p.box(stripe, Vector3(4, 83, 4), WHITE, Vector3(0, a, 0.42 if i % 2 else -0.42))
	p.finish(parent)
	for s: int in [-1, 1]:
		p = W.new()
		p.lathe(Vector3(0, -57, 0), Vector3(39, 115, 39), WHITE)
		p.lathe(Vector3(0, -94, 0), Vector3(43, 60, 43), INK)
		p.lathe(Vector3(0, -69, 0), Vector3(47, 8, 47), GOLD)
		p.ball(BOOT_CENTER * 1000., BOOT_RADII * 2000., INK)
		var leg := p.finish(parent, Vector3(s * 28, 143, 0))
		leg.name = "Leg%d" % s
		p = W.new()
		p.lathe(Vector3(0, -36, 0), Vector3(36, 74, 36), RED)
		p.lathe(Vector3(0, -64, 0), Vector3(40, 14, 40), GOLD)
		p.ball(Vector3(0, -78, 0), Vector3.ONE * 40, WHITE)
		p.lathe(Vector3(-s * 23, -92, 44), Vector3(7, 107, 7), GOLD, Vector3(1.89, -0.48 * s, 0))
		p.ball(Vector3(-s * 46, -108, 88), Vector3.ONE * 21, RED)
		var arm := p.finish(parent, Vector3(s * 78, 243, 0))
		arm.name = "Arm%d" % s
	p = W.new()
	p.lathe(Vector3(0, 0, 20), Vector3(15, 64, 15), GOLD, Vector3(PI / 2, 0, 0))
	for s: int in [-1, 1]:
		p.hoop(Vector3(25 * s, 0, 0), 54, GOLD)
	p.finish(parent, Vector3(0, 218, -99)).name = "Key"


static func parcel() -> Node3D:
	var item := Node3D.new()
	var p := W.new()
	p.box(Vector3.ZERO, Vector3(338, 252, 66), W.GREEN)
	p.box(Vector3(0, 0, -30), Vector3(342, 256, 7), INK)
	for corner: int in [-1, 1]:
		p.box(Vector3(130 * corner, 0, 24), Vector3(81, 249, 9), INK)
	p.box(Vector3(0, 0, 39), Vector3(351, 264, 25), RED)
	for s: int in [-1, 1]:
		p.box(Vector3(0, 113 * s, 52), Vector3(348, 4, 3), GOLD)
		p.box(Vector3(161 * s, 0, 52), Vector3(4, 260, 3), GOLD)
		p.hoop(Vector3(s * 33, 26, 74), 68, GOLD)
		p.box(Vector3(s * 25, -30, 63), Vector3(24, 91, 6), GOLD, Vector3(0, 0, s * 0.6))
	p.box(Vector3(0, 0, 12), Vector3(353, 30, 88), GOLD)
	p.box(Vector3(0, 0, 12), Vector3(33, 267, 89), GOLD)
	for side: int in [-1, 1]:
		for row: int in [-1, 1]:
			p.box(
				Vector3(side * 145, row * 93, 54), Vector3(21, 21, 4), GOLD, Vector3(0, 0, PI * .25)
			)
			p.ball(Vector3(side * 145, row * 93, 58), Vector3.ONE * 10, INK)
	p.box(Vector3(86, -51, 58), Vector3(82, 42, 5), WHITE, Vector3(0, 0, -.24))
	for i: int in 11:
		p.box(
			Vector3(62 + i * 5, -44 - i * 1.24, 61),
			Vector3(1 + i % 3, 23, 2),
			INK,
			Vector3(0, 0, -.24)
		)
	p.ball(Vector3(0, 0, 77), Vector3.ONE * 48, INK)
	p.hoop(Vector3(0, 0, 95), 39, GOLD)
	p.ball(Vector3(0, 0, 98), Vector3.ONE * 24, Color("e63613"))
	for i: int in 8:
		var a := i * PI * .25
		p.box(Vector3(59 * cos(a), 59 * sin(a), 54), Vector3(12, 3, 3), GOLD, Vector3(0, 0, a))
	p.finish(item, Vector3(0, 1340, 47))
	return item


static func bauble() -> Node3D:
	var item := Node3D.new()
	item.name = "FlashBauble"
	var globe := SphereMesh.new()
	globe.radius = GLASS_RADIUS
	globe.height = GLASS_RADIUS * 2.
	globe.radial_segments = 56
	globe.rings = 31
	var glass := MeshInstance3D.new()
	glass.name = "RubyGlass"
	glass.mesh = globe
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://scripts/gameplay/bauble.gdshader")
	glass.material_override = finish
	glass.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	item.add_child(glass)
	# WHY: Fluted brass crown and the split ring catch light independently of the glass.
	var p := W.new()
	p.lathe(Vector3(0, 41, 0), Vector3(29, 11, 29), GOLD, Vector3.ZERO, .86)
	p.lathe(Vector3(0, 46, 0), Vector3(27, 2.5, 27), INK)
	p.lathe(Vector3(0, 48, 0), Vector3(28, 2, 28), GOLD)
	for i: int in 16:
		var a := i * TAU / 16.
		p.ball(Vector3(13.3 * sin(a), 40., 13.3 * cos(a)), Vector3(3.0, 10., 3.0), GOLD)
	p.box(Vector3(0, 50, 0), Vector3(9, 5, 6), INK)
	p.hoop(Vector3(0, 61, 0), 26, GOLD)
	p.box(Vector3(12, 50, 0), Vector3(25, 3.6, 8), INK, Vector3(0, 0, -.11))
	p.box(Vector3(32, 36, 0), Vector3(3.6, 31, 8), INK, Vector3(0, 0, .64))
	p.ball(Vector3(5, 51, 3.2), Vector3(4.8, 4.8, 2), GOLD)
	p.finish(item).name = "Crown"
	return item


## Contact stays on the floor while the figure bobs and pivots.
static func contact(parent: Node3D) -> void:
	var shape := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(.32, .29)
	shape.mesh = plane
	shape.position.y = .003
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/gameplay/footprint.gdshader")
	shape.material_override = material
	parent.add_child(shape)

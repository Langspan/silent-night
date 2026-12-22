## A wind-up drummer, a parcel and a blown-glass ornament from the same workbench.
class_name ToyDesign
extends RefCounted

const W := preload("res://scripts/gameplay/workshop.gd")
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
		p.ball(Vector3(0, -125, 14), Vector3(47, 36, 81), INK)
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
	p.finish(item, Vector3(0, 1340, 47))
	return item


static func bauble() -> Node3D:
	var item := Node3D.new()
	var p := W.new()
	p.ball(Vector3.ZERO, Vector3.ONE * 81, RED)
	p.lathe(Vector3.ZERO, Vector3(82, 7, 82), GOLD)
	for s: int in [-1, 1]:
		p.lathe(Vector3(0, s * 8, 0), Vector3(81, 1.8, 81), GOLD)
		for i: int in 12:
			var a := TAU * i / 12
			p.box(
				Vector3(sin(a) * 35.6, s * 19, cos(a) * 35.6),
				Vector3(6, 6, 3),
				WHITE,
				Vector3(-s * .48, a, .785)
			)
		p.lathe(Vector3(0, s * 31, 0), Vector3(56, 2, 56), GOLD)
	p.lathe(Vector3(0, 45, 0), Vector3(30, 3, 30), INK)
	p.lathe(Vector3(0, 41, 0), Vector3(28, 17, 28), GOLD)
	p.hoop(Vector3(0, 55, 0), 22, GOLD)
	var shell := p.finish(item)
	(shell.material_override as ShaderMaterial).set_shader_parameter("glass", true)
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

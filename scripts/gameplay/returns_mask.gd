## Hand-painted shop-window faces. The mayor wears the key to the city.
class_name ReturnsMask
extends RefCounted

const INK := Color("211a1c")
const BONE := Color("d8b788")
const RED := Color("93211a")
const GOLD := Workshop.BRASS


static func fit(body: SoldierBody) -> void:
	var n := body.seed_id
	var oak: Color = [BONE, Color("9b542a"), Color("dfc892"), Color("a49478")][n % 4]
	var trim: Color = [Color("182942"), Color("3c775e"), Color("b53922"), Color("354251")][n % 4]
	var p := Workshop.new()
	p.ball(Vector3(0, 1, 48), Vector3(184, 219, 151), oak)
	p.lathe(Vector3(0, -28, 55), Vector3(152, 129, 120), oak, Vector3.ZERO, 1.12)
	p.lathe(Vector3(0, 84, 12), Vector3(196, 31, 220), trim)
	p.lathe(Vector3(0, 70, 12), Vector3(198, 5, 221), GOLD)
	for s: int in [-1, 1]:
		var tilt := Vector3(0, 0.34 * s, 0.19 * s)
		p.ball(Vector3(37 * s, 10, 109), Vector3(61, 29, 22), INK, tilt)
		p.ball(Vector3(35 * s, 9, 119), Vector3(20, 16, 6), Color("9f7440"), tilt)
		p.ball(Vector3(35 * s, 9, 122), Vector3(10, 15, 5), INK, tilt)
		p.ball(Vector3(38 * s, 12, 125), Vector3.ONE * 3.5, Color.WHITE)
		p.box(Vector3(40 * s, 32, 107), Vector3(65, 14, 14), INK, Vector3(0, 0.35 * s, s * 0.31))
		p.ball(Vector3(s * 57, -15, 99), Vector3(34, 37, 11), RED, Vector3(0, 0.60 * s, 0))
		p.ball(Vector3(26 * s, -35, 117), Vector3(63, 20, 21), INK, Vector3(0, s * 0.22, 0.17 * s))
		p.ball(Vector3(56 * s, -27, 103), Vector3(33, 12, 13), INK, Vector3(0, 0.5 * s, 0.55 * s))
		p.box(Vector3(s * 42, -65, 109), Vector3(6, 55, 14), trim)
		p.ball(Vector3(s * 83, 0, 42), Vector3(24, 21, 24), GOLD)
	p.box(Vector3(0, -60, 112), Vector3(78, 33, 13), INK)
	for i: int in 7:
		p.box(Vector3((i - 3) * 10, -60, 119), Vector3(8.2, 25, 6), BONE)
	p.box(Vector3(0, -60, 123), Vector3(72, 2.2, 3), INK)
	p.lathe(Vector3(0, -9, 127), Vector3(28, 57, 36), oak, Vector3(-0.26, 0, 0), 0.45)
	p.ball(Vector3(0, -27, 134), Vector3(27, 18, 27), trim)
	if n == 0:
		p.lathe(Vector3(0, 119, 6), Vector3(226, 69, 238), trim, Vector3(.10, 0, 0), 1.23)
		p.lathe(Vector3(0, 151, 8), Vector3(281, 12, 298), INK, Vector3(.1, 0, 0))
		p.lathe(Vector3(0, 90, 14), Vector3(229, 11, 250), GOLD)
		p.ball(Vector3(0, 68, 103), Vector3(237, 16, 154), INK, Vector3(.105, 0, 0))
		p.ball(Vector3(0, 67, 107), Vector3(219, 9, 154), GOLD, Vector3(.105, 0, 0))
		p.hoop(Vector3(0, 127, 146), 30, GOLD)
		p.box(Vector3(0, 102, 145), Vector3(6, 30, 9), GOLD)
		p.box(Vector3(5, 94, 147), Vector3(14, 7, 8), GOLD)
		p.hoop(Vector3(-38, 9, 133), 56, GOLD)
		for i: int in 9:
			p.ball(Vector3(-62 - i * 1.9, -3 - i * 9, 119 - 1.8 * i), Vector3.ONE * 7, GOLD)
	else:
		for i: int in range(1 + n % 3):
			p.box(
				Vector3((i - n % 3 * 0.5) * 12, 85, 123),
				Vector3(6, 18, 4),
				GOLD,
				Vector3(0, 0, -0.28)
			)
	# WHY: the back of the mask is at eye level throughout a restraint.
	p.ball(Vector3(0, -6, -51), Vector3(175, 201, 140), Color("392522"))
	p.lathe(Vector3(0, 7, -41), Vector3(189, 27, 173), Color("723627"))
	p.lathe(Vector3(0, -5, -41), Vector3(191, 3, 174), GOLD)
	p.box(Vector3(0, 7, -129), Vector3(46, 29, 6), GOLD)
	p.box(Vector3(0, 7, -133), Vector3(39, 22, 5), INK)
	p.box(Vector3(-9, 7, -137), Vector3(28, 4, 3), GOLD)
	for side: int in [-1, 1]:
		p.ball(Vector3(34 * side, 7, -122), Vector3.ONE * 8, GOLD)
		p.box(Vector3(side * 52, 43, -102), Vector3(9, 53, 5), trim, Vector3(.25, -side * .54, 0))
	p.lathe(Vector3(0, -108, -53), Vector3(169, 51, 172), trim, Vector3(.18, 0, 0), .94)
	p.lathe(Vector3(0, -94, -51), Vector3(173, 7, 173), RED, Vector3(.18, 0, 0))
	var holder := BoneAttachment3D.new()
	holder.bone_name = "Head"
	body.skeleton.add_child(holder)
	var rest := body.skeleton.get_bone_global_rest(body.skeleton.find_bone("Head"))
	var face := p.finish(holder)
	face.transform = (
		(body.skeleton_to_model() * rest).affine_inverse()
		* Transform3D(Basis(), Vector3(0, 1.648, .043))
	)

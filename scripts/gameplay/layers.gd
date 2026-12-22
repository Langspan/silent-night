## Physics layer bits shared by the world, bullets and people.
class_name Layers
extends RefCounted

const WORLD := 1
const PANEL := 2
const BLOCKER := 4
const PERSON := 8
const PLAYER := 16
## An open or broken window. Walking bodies stop at it; someone climbing through does not.
const GAP := 32
## An open door leaf once it has come to rest.
const LEAF := 64
const WALK_MASK := WORLD | BLOCKER | GAP | LEAF
const CLIMB_MASK := WORLD | BLOCKER | LEAF
const BARREL_MASK := WORLD | BLOCKER | PANEL
const SIGHT_MASK := WORLD | PANEL
const BULLET_MASK := WORLD | PANEL | PERSON | PLAYER

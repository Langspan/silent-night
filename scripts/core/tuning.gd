## Every number that shapes how a mission feels. The F1 menu edits these live.
class_name Tuning
extends Resource

@export_range(0.5, 3.0) var walk_speed: float = 1.9
@export_range(1.0, 6.0) var run_speed: float = 3.9
@export_range(0.3, 2.0) var crouch_speed: float = 1.05
@export_range(0.0002, 0.006) var mouse_sensitivity: float = 0.0019
@export_range(50.0, 100.0) var field_of_view: float = 72.0
@export_range(4, 14) var captors: int = 8
@export_range(20.0, 240.0) var hostage_deadline: float = 95.0
@export_range(0.1, 2.0) var captor_reaction: float = 0.8
@export_range(0.5, 8.0) var captor_spread: float = 4.4
@export_range(5.0, 80.0) var captor_damage: float = 26.0
@export_range(0.05, 1.0) var elf_reaction: float = 0.38
@export_range(0.2, 6.0) var elf_spread: float = 1.1
@export_range(1.0, 12.0) var flash_time: float = 5.0
@export_range(1.0, 10.0) var pick_time: float = 4.5
@export_range(0.5, 8.0) var pry_time: float = 3.0
@export_range(0.5, 5.0) var charge_time: float = 2.0
@export_range(0.5, 5.0) var untie_time: float = 2.6
@export_range(1.0, 30.0) var night_vision_gain: float = 9.0

var reduce_motion := false

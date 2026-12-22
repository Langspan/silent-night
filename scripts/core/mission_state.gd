## Objective, clock and scorekeeping for one mission.
class_name MissionState
extends RefCounted

enum Phase { FIND, ESCORT, WON, LOST }

var phase := Phase.FIND
var elapsed := 0.0
var alarm := false
var alarm_time := 0.0
var captors_total := 0
var diversions := 0
var grabs := 0
var captors_down := 0
var captors_arrested := 0
var elves_down := 0
var shots_fired := 0
var shots_hit := 0
var unlawful := 0
var fail_reason := ""
## Where the team last reported Santa: a room id and how to say it. Empty until someone sees him.
var reported_room := ""
var reported_name := ""
## True once Alder has seen Santa with their own eyes.
var identified := false


func tick(delta: float) -> void:
	if is_over():
		return
	elapsed += delta
	if alarm:
		alarm_time += delta


func is_over() -> bool:
	return phase == Phase.WON or phase == Phase.LOST


func raise_alarm() -> bool:
	if alarm:
		return false
	alarm = true
	return true


## A sighting from the squad. Late radio calls never move the objective backwards.
func report_room(id: String, spoken_name: String) -> bool:
	if phase != Phase.FIND or identified or id == reported_room:
		return false
	reported_room = id
	reported_name = spoken_name
	return true


func identify() -> bool:
	if phase != Phase.FIND or identified:
		return false
	identified = true
	return true


func free_hostage() -> void:
	if phase == Phase.FIND:
		identified = true
		phase = Phase.ESCORT


func extract() -> void:
	if phase == Phase.ESCORT:
		phase = Phase.WON


func fail(reason: String) -> void:
	if not is_over():
		phase = Phase.LOST
		fail_reason = reason


func objective() -> String:
	match phase:
		Phase.FIND:
			if identified:
				return "Free Santa"
			return "Find Santa" if reported_room == "" else "Reach the %s" % reported_name
		Phase.ESCORT:
			return "Escort Santa to the sleigh"
		Phase.WON:
			return "Santa extracted"
	return fail_reason


## The one-line verdict on the debrief.
func verdict() -> String:
	if phase == Phase.LOST:
		return fail_reason
	if unlawful > 0:
		return "Santa is home. The Unit has questions about a man who had surrendered."
	if elves_down > 0:
		return "Santa is home. Not everyone who went in walked out."
	if not alarm:
		if shots_fired > 0 or captors_down > 0:
			return "Santa is home. Nobody got a call out."
		return (
			"No alarm. Put the drummer up for a medal."
			if diversions > 0
			else "Nobody woke up. Silent night."
		)
	return "Santa is home. The neighbours heard it."


static func clock(seconds: float) -> String:
	var whole := int(seconds)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [whole / 60, whole % 60]

# TravelConsole (Module C) — interactable travel console.
# use(destination_id) emits travel_requested(destination_id). Module D's
# UI listens to that signal and shows the travel / destination picker;
# this script owns no UI. Also usable as a plain Area3D interactable:
# interact() opens travel to the first destination. The integrator places
# this script on the console Area3D in the shuttle / station scenes and
# connects travel_requested to D's travel UI.
extends Area3D

signal travel_requested(destination_id: String)

@export var destinations: Array[String] = [
	"meridian_station",
	"kestrel_hauler",
	"satellite_worksite",
	"debris_field",
	"derelict",
	"work_platform",
]

@export var console_id: String = "travel_console"


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 8
	collision_mask = 2
	set_meta("console_id", console_id)


func get_destinations() -> Array[String]:
	return destinations


func use(destination_id: String = "") -> void:
	var target: String = destination_id
	if target.is_empty():
		if destinations.is_empty():
			push_warning("TravelConsole: no destinations configured")
			return
		target = destinations[0]
	travel_requested.emit(target)


func interact() -> void:
	use()


func is_destination_available(destination_id: String) -> bool:
	return destinations.has(destination_id)

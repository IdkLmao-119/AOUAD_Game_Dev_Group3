class_name StageData
extends DatabaseEntry

@export var scene_id: String = ""
@export var unlock_flag: String = ""


func get_id_prefix() -> String:
	return "stage_"

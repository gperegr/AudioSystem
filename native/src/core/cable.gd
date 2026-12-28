class_name Cable
extends RefCounted

var from: Port
var to: Port
var label := ""
var color := "" ## Custom "#rrggbb", empty for the connector's own colour.
var hidden := false
var slack := 5.0


func _init(output: Port, input: Port) -> void:
	from = output
	to = input


func touches(device: Device) -> bool:
	return from.device == device or to.device == device

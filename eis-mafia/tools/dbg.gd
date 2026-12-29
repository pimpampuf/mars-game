extends Node
var m
func _ready() -> void: m = get_parent(); run()
func run() -> void:
	await get_tree().create_timer(0.3).timeout; print("a ", Time.get_ticks_msec()); m.play(); print("b ", Time.get_ticks_msec())
	for i in 60: await get_tree().process_frame; if i % 10 == 0: print(i, " ", Time.get_ticks_msec(), " t ", m.s.time)
	get_tree().quit()

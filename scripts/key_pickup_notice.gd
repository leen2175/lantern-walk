extends PanelContainer


func appear() -> void:
	show()
	var fade := create_tween()
	fade.tween_interval(1.8)
	fade.tween_property(self, "modulate:a", 0.0, 0.25)
	fade.tween_callback(hide)

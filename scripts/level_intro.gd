extends CenterContainer

@export var level_number := 0
@export var level_name := ""
@export var theme_line := ""


func _ready() -> void:
	if level_number <= 0:
		hide()
		return
	$Card/Lines/Title.text = "第 %d 关 · %s" % [level_number, level_name]
	$Card/Lines/Theme.text = theme_line
	var fade := create_tween()
	fade.tween_interval(2.6)
	fade.tween_property(self, "modulate:a", 0.0, 0.4)
	fade.tween_callback(hide)

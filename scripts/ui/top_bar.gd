class_name TopBar
extends Control
## Górny pasek: tytuł ekranu po lewej, waluty (skrzynki, diamenty, gotówka) po prawej.

@export var title: String = "":
	set(value):
		title = value
		if is_node_ready():
			_title_label.text = value

@onready var _title_label: Label = $Title


func _ready() -> void:
	_title_label.text = title

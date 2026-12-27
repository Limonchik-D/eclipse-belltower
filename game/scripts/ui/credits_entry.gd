class_name CreditsEntry
extends VBoxContainer
## Раздел титров на экране.

@onready var _heading: Label = $Heading
@onready var _body: Label = $Body


func fill(section: CreditsSection) -> void:
	_heading.text = section.heading
	_body.text = section.body
	_body.add_theme_font_size_override(&"font_size", section.body_size)

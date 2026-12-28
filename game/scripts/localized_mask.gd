class_name LocalizedMask
extends Node
## Надпись, выцарапанная на камне или дереве, — на языке игры. Геометрия и материал одни на все языки, меняется только маска.

@export var material: ShaderMaterial
## Русская маска. Остальные лежат рядом, см. GameSettings.get_localized_texture.
@export var texture: Texture2D


func _ready() -> void:
	GameSettings.language_changed.connect(_show_language)
	_show_language()


func _show_language() -> void:
	material.set_shader_parameter(&"mask_tex", GameSettings.get_localized_texture(texture))

class_name Acts
extends RefCounted
## Перечень актов и пути к их сценам. Новый акт достаточно добавить сюда.

enum Id { NONE, CRYPT, NAVE, TRANSEPT, BELLTOWER, COURTYARD }

## Номера актов для меню, по порядку Id.
const NUMERALS: Array[String] = ["", "I", "II", "III", "IV", "V"]

const FIRST: Id = Id.CRYPT

const SCENES: Dictionary[Id, String] = {
	Id.CRYPT: "res://scenes/acts/Act1_Crypt.tscn",
	Id.NAVE: "res://scenes/acts/Act2_Nave_Emporia.tscn",
	Id.TRANSEPT: "res://scenes/acts/Act3_Transept_Chapels.tscn",
	Id.BELLTOWER: "res://scenes/acts/Act4_Belltower_Roof.tscn",
	Id.COURTYARD: "res://scenes/acts/Act5_Courtyard_Dawn.tscn",
}

class_name Acts
extends RefCounted
## Перечень актов и пути к их сценам. Новый акт достаточно добавить сюда.

enum Id { NONE, CRYPT, NAVE, TRANSEPT, BELLTOWER, COURTYARD }

const FIRST: Id = Id.CRYPT

const SCENES: Dictionary[Id, String] = {
	Id.CRYPT: "res://scenes/acts/Act1_Crypt.tscn",
	Id.NAVE: "res://scenes/acts/Act2_Nave_Emporia.tscn",
}

class_name TriforiumSiege
extends Node3D
## Осада Восточного трифория. Обычно Звонарь туда не заходит, но если игрок пересиживает там тревогу, он звонит у двери и входит.
## Проход для него — отдельная навигационная область и две связи в дверях, по умолчанию выключенные.

## Сколько секунд тревоги рядом игрок может пересидеть внутри.
@export var triforium_siege_sec: float = 12.0
## Дальше этого от игрока Звонарь не осаждает.
@export var siege_range: float = 16.0
## На сколько отсчёт убывает за секунду, если Звонарь успокоился или ушёл.
@export var siege_cooling: float = 0.5
## Игрок вышел, и столько секунд идёт спокойный обход: отсчёт начинается заново.
@export var siege_reset_sec: float = 3.0
## Звонарь вышел и столько секунд спокойно обходит собор: проход снова закрыт. Следующая осада начнётся с нового отсчёта и звона.
@export var close_delay: float = 2.0

## Сколько секунд осады набралось.
var pressure: float = 0.0
var is_access_open: bool = false

var _player: PlayerController
var _bellringer: FacelessBellringer
var _calm_time: float = 0.0

@onready var _zone: Area3D = $Zone
@onready var _region: NavigationRegion3D = $Region
@onready var _links: Array[NavigationLink3D] = [$LinkNorth, $LinkSouth]
@onready var _doors: Array[Marker3D] = [$DoorNorth, $DoorSouth]


func _ready() -> void:
	set_physics_process(false)
	_set_access(false)


func begin(player: PlayerController, bellringer: FacelessBellringer) -> void:
	_player = player
	_bellringer = bellringer
	_bellringer.siege_warned.connect(_set_access.bind(true))
	set_physics_process(true)


func reset() -> void:
	pressure = 0.0
	_calm_time = 0.0
	_set_access(false)


func _physics_process(delta: float) -> void:
	var is_player_inside := _zone.overlaps_body(_player)
	var is_calm := _bellringer.ai_state == FacelessBellringer.AIState.PATROL
	_bellringer.is_player_besieged = is_player_inside
	if is_access_open:
		var is_over := is_calm and not _zone.overlaps_body(_bellringer)
		_calm_time = _calm_time + delta if is_over else 0.0
		if _calm_time >= close_delay:
			reset()
		return
	if _bellringer.ai_state == FacelessBellringer.AIState.SIEGE:
		return

	if is_player_inside:
		_calm_time = 0.0
		pressure = pressure + delta if _is_pressed() else maxf(0.0, pressure - siege_cooling * delta)
		if pressure >= triforium_siege_sec:
			_start_siege()
	else:
		_calm_time = _calm_time + delta if is_calm else 0.0
		if _calm_time >= siege_reset_sec:
			pressure = 0.0


## Звонарь на этом же этаже, близко и ищет игрока.
func _is_pressed() -> bool:
	var offset := _bellringer.global_position - _player.global_position
	return _bellringer.is_alarmed() and absf(offset.y) < _bellringer.catch_height and offset.length() <= siege_range


## Входит в ближнюю к себе дверь и идёт до дальней: просидеть в другом конце не выйдет.
func _start_siege() -> void:
	var from := _bellringer.global_position
	var is_north := from.distance_to(_doors[0].global_position) < from.distance_to(_doors[1].global_position)
	var near := _doors[0] if is_north else _doors[1]
	var far := _doors[1] if is_north else _doors[0]
	_bellringer.start_siege(near.global_position, far.global_position)


func _set_access(is_open: bool) -> void:
	is_access_open = is_open
	_calm_time = 0.0
	_region.enabled = is_open
	for link: NavigationLink3D in _links:
		link.enabled = is_open

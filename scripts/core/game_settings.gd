class_name GameSettings
extends Node
## Player preferences: volumes, look sensitivity and the graphics preset. Autoloaded as "SettingsService".

signal changed()
## Separate from `changed`: re-applying a preset walks the whole location.
signal graphics_changed()

enum Graphics {
	HIGH = 0,
	BALANCED = 1,
}

const SERVICE_NAME: String = "SettingsService"
const DEFAULT_PATH: String = "user://settings.cfg"
const BUS_MASTER: StringName = &"Master"
const BUS_SFX: StringName = &"SFX"
const BUS_AMBIENT: StringName = &"Ambient"
const BUSES: Array[StringName] = [BUS_MASTER, BUS_SFX, BUS_AMBIENT]
const MIN_SENSITIVITY: float = 0.3
const MAX_SENSITIVITY: float = 3.0
const SECTION_AUDIO: String = "audio"
const SECTION_CONTROLS: String = "controls"
const SECTION_GRAPHICS: String = "graphics"

var mouse_sensitivity: float = 1.0:
	set(value):
		mouse_sensitivity = clampf(value, MIN_SENSITIVITY, MAX_SENSITIVITY)
var touch_sensitivity: float = 1.0:
	set(value):
		touch_sensitivity = clampf(value, MIN_SENSITIVITY, MAX_SENSITIVITY)
var graphics: Graphics = Graphics.HIGH

var _volumes: Dictionary = {}
var _path: String = DEFAULT_PATH


static func get_instance(tree: SceneTree) -> GameSettings:
	if tree == null or tree.root == null:
		return null
	var existing: GameSettings = tree.root.get_node_or_null(SERVICE_NAME) as GameSettings
	if existing != null:
		return existing
	var created: GameSettings = GameSettings.new()
	created.name = SERVICE_NAME
	tree.root.add_child(created)
	return created


## The sound players name these buses, so they must exist before the first sound.
static func ensure_buses() -> void:
	for bus: StringName in [BUS_SFX, BUS_AMBIENT]:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, BUS_MASTER)


## Phones start with the cheaper preset.
static func get_default_graphics() -> Graphics:
	return Graphics.BALANCED if OS.has_feature("mobile") else Graphics.HIGH


func _ready() -> void:
	ensure_buses()
	_load()


## Android: Back closes panels, pauses and skips scenes exactly like Escape. Settings are never lost
## when the system closes the game with a panel still open.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			for is_pressed: bool in [true, false]:
				var event: InputEventAction = InputEventAction.new()
				event.action = InputActions.RELEASE_MOUSE
				event.pressed = is_pressed
				Input.parse_input_event(event)
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			save()


func use_settings_path(path: String) -> void:
	_path = path
	_load()


func get_volume(bus: StringName) -> float:
	return _volumes.get(bus, 1.0) as float


func set_volume(bus: StringName, volume: float) -> void:
	_volumes[bus] = clampf(volume, 0.0, 1.0)
	_apply_volume(bus)
	changed.emit()


func set_graphics(preset: Graphics) -> void:
	graphics = preset
	graphics_changed.emit()
	changed.emit()


func reset_to_defaults() -> void:
	_set_defaults()
	_apply_all()


func save() -> bool:
	var config: ConfigFile = ConfigFile.new()
	for bus: StringName in BUSES:
		config.set_value(SECTION_AUDIO, bus, get_volume(bus))
	config.set_value(SECTION_CONTROLS, "mouse", mouse_sensitivity)
	config.set_value(SECTION_CONTROLS, "touch", touch_sensitivity)
	config.set_value(SECTION_GRAPHICS, "preset", int(graphics))
	var err: Error = config.save(_path)
	if err != OK:
		push_warning("GameSettings: cannot save '%s' (%s)." % [_path, error_string(err)])
	return err == OK


func _load() -> void:
	_set_defaults()
	var config: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(_path) and config.load(_path) == OK:
		for bus: StringName in BUSES:
			_volumes[bus] = clampf(_read_number(config, SECTION_AUDIO, bus, 1.0), 0.0, 1.0)
		mouse_sensitivity = _read_number(config, SECTION_CONTROLS, "mouse", 1.0)
		touch_sensitivity = _read_number(config, SECTION_CONTROLS, "touch", 1.0)
		var preset: int = int(_read_number(config, SECTION_GRAPHICS, "preset", float(get_default_graphics())))
		if Graphics.values().has(preset):
			graphics = preset as Graphics
	_apply_all()


func _set_defaults() -> void:
	for bus: StringName in BUSES:
		_volumes[bus] = 1.0
	mouse_sensitivity = 1.0
	touch_sensitivity = 1.0
	graphics = get_default_graphics()


func _apply_all() -> void:
	for bus: StringName in BUSES:
		_apply_volume(bus)
	graphics_changed.emit()
	changed.emit()


func _apply_volume(bus: StringName) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var volume: float = get_volume(bus)
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.001)))


static func _read_number(config: ConfigFile, section: String, key: String, fallback: float) -> float:
	var value: Variant = config.get_value(section, key, fallback)
	if value is float:
		return value as float
	if value is int:
		return float(value as int)
	return fallback

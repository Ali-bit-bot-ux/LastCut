class_name RadioDialogueManager
extends Node

const SPEAKER_VICTOR: StringName = &"victor"
const SPEAKER_DAN: StringName = &"dan"
const SPEAKER_COMMANDER: StringName = &"commander"
const SPEAKER_BROKER: StringName = &"broker"
const SPEAKER_NEWS: StringName = &"news"
const SPEAKER_SYSTEM: StringName = &"system"

const VICTOR_COLOR: Color = Color(0.45, 0.88, 1.0, 1.0)
const DAN_COLOR: Color = Color(1.0, 0.68, 0.32, 1.0)
const COMMANDER_COLOR: Color = Color(1.0, 0.36, 0.32, 1.0)
const BROKER_COLOR: Color = Color(0.86, 0.74, 0.42, 1.0)
const SYSTEM_COLOR: Color = Color(0.85, 0.88, 0.92, 1.0)

signal line_started(speaker_id: StringName, speaker_name: String, text: String, accent_color: Color)
signal line_finished()
signal queue_completed()

var _queue: Array[Dictionary] = []
var _triggered_events: Dictionary = {}
var _is_playing: bool = false
var _time_remaining: float = 0.0
var _current_speaker: StringName = &""
var _current_text: String = ""


func _process(delta: float) -> void:
	if not _is_playing:
		return
	_time_remaining -= delta
	if _time_remaining <= 0.0:
		line_finished.emit()
		_play_next()


func enqueue_line(speaker_id: StringName, text: String, duration: float = 3.6) -> void:
	if text.is_empty():
		return
	_queue.append({
		"speaker": speaker_id,
		"text": text,
		"duration": maxf(duration, 0.05),
	})
	if not _is_playing:
		_play_next()


func enqueue_exchange(lines: Array[Dictionary]) -> void:
	for entry: Dictionary in lines:
		var speaker_var: Variant = entry.get("speaker", SPEAKER_SYSTEM)
		var speaker_id: StringName = speaker_var as StringName if speaker_var is StringName else StringName(str(speaker_var))
		var text: String = str(entry.get("text", ""))
		var duration: float = _extract_duration(entry)
		enqueue_line(speaker_id, text, duration)


func trigger_once(event_id: StringName, lines: Array[Dictionary]) -> bool:
	if _triggered_events.has(event_id):
		return false
	_triggered_events[event_id] = true
	enqueue_exchange(lines)
	return true


func has_triggered(event_id: StringName) -> bool:
	return _triggered_events.has(event_id)


func skip_current() -> void:
	if not _is_playing:
		return
	line_finished.emit()
	_play_next()


func clear() -> void:
	_queue.clear()
	_is_playing = false
	_time_remaining = 0.0
	_current_speaker = &""
	_current_text = ""
	queue_completed.emit()


func is_playing() -> bool:
	return _is_playing


func get_current_speaker() -> StringName:
	return _current_speaker


func get_current_text() -> String:
	return _current_text


func get_queue_size() -> int:
	return _queue.size()


func _play_next() -> void:
	if _queue.is_empty():
		_is_playing = false
		_time_remaining = 0.0
		_current_speaker = &""
		_current_text = ""
		queue_completed.emit()
		return

	var next_item: Dictionary = _queue.pop_front() as Dictionary
	var speaker_var: Variant = next_item.get("speaker", SPEAKER_SYSTEM)
	_current_speaker = speaker_var as StringName if speaker_var is StringName else StringName(str(speaker_var))
	_current_text = str(next_item.get("text", ""))
	_time_remaining = _extract_duration(next_item)
	_is_playing = true

	var display_name: String = _get_speaker_name(_current_speaker)
	var accent: Color = _get_speaker_color(_current_speaker)
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_RADIO_CLICK, -8.0)
	line_started.emit(_current_speaker, display_name, _current_text, accent)


func _extract_duration(entry: Dictionary) -> float:
	var duration_var: Variant = entry.get("duration", 3.6)
	if duration_var is float:
		return duration_var as float
	if duration_var is int:
		return float(duration_var as int)
	return 3.6


func _get_speaker_name(speaker_id: StringName) -> String:
	match speaker_id:
		SPEAKER_VICTOR:
			return "ВИКТОР"
		SPEAKER_DAN:
			return "ДЭН"
		SPEAKER_COMMANDER:
			return "КОМАНДИР"
		SPEAKER_BROKER:
			return "БРОКЕР"
		SPEAKER_NEWS:
			return "РАДИО"
	return "РАЦИЯ"


func _get_speaker_color(speaker_id: StringName) -> Color:
	match speaker_id:
		SPEAKER_VICTOR:
			return VICTOR_COLOR
		SPEAKER_DAN:
			return DAN_COLOR
		SPEAKER_COMMANDER:
			return COMMANDER_COLOR
		SPEAKER_BROKER:
			return BROKER_COLOR
	return SYSTEM_COLOR

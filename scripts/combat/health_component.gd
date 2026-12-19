class_name HealthComponent
extends Node

signal health_changed(current_hp: float, max_hp: float)
signal damaged(amount: float, source: Node)
signal downed(bleedout_seconds: float)
signal bleedout_updated(remaining_seconds: float)
signal revived(current_hp: float)
signal depleted()

@export var max_health: float = 100.0
@export var allow_downed: bool = false
@export var bleedout_duration: float = 30.0
@export var revive_health_ratio: float = 0.5

var _current_health: float = 100.0
var _is_downed: bool = false
var _is_dead: bool = false
var _bleedout_remaining: float = 0.0
var _last_reported_bleedout_sec: int = -1


func _ready() -> void:
	_current_health = maxf(max_health, 1.0)


func _process(delta: float) -> void:
	if not _is_downed or _is_dead:
		return
	_bleedout_remaining = maxf(_bleedout_remaining - delta, 0.0)
	var whole_sec: int = ceili(_bleedout_remaining)
	if whole_sec != _last_reported_bleedout_sec:
		_last_reported_bleedout_sec = whole_sec
		bleedout_updated.emit(_bleedout_remaining)
	if _bleedout_remaining <= 0.0:
		_is_downed = false
		_is_dead = true
		depleted.emit()


func configure(new_max_hp: float, enable_downed: bool, bleedout_sec: float = 30.0) -> void:
	max_health = maxf(new_max_hp, 1.0)
	allow_downed = enable_downed
	bleedout_duration = maxf(bleedout_sec, 0.05)
	_current_health = max_health
	_is_downed = false
	_is_dead = false
	_bleedout_remaining = 0.0
	_last_reported_bleedout_sec = -1
	health_changed.emit(_current_health, max_health)


func take_damage(amount: float, source: Node = null) -> float:
	if amount <= 0.0 or _is_dead or _is_downed:
		return 0.0

	var prev: float = _current_health
	_current_health = maxf(_current_health - amount, 0.0)
	var applied: float = prev - _current_health
	damaged.emit(applied, source)
	health_changed.emit(_current_health, max_health)

	if _current_health <= 0.0:
		if allow_downed:
			_is_downed = true
			_bleedout_remaining = bleedout_duration
			_last_reported_bleedout_sec = ceili(_bleedout_remaining)
			downed.emit(_bleedout_remaining)
			bleedout_updated.emit(_bleedout_remaining)
		else:
			_is_dead = true
			depleted.emit()

	return applied


func revive(ratio_override: float = -1.0) -> bool:
	if not _is_downed or _is_dead:
		return false
	var ratio: float = revive_health_ratio if ratio_override < 0.0 else ratio_override
	ratio = clampf(ratio, 0.05, 1.0)
	_is_downed = false
	_bleedout_remaining = 0.0
	_last_reported_bleedout_sec = -1
	_current_health = clampf(max_health * ratio, 1.0, max_health)
	revived.emit(_current_health)
	health_changed.emit(_current_health, max_health)
	return true


func get_current_health() -> float:
	return _current_health


func get_max_health() -> float:
	return max_health


func is_downed() -> bool:
	return _is_downed


func is_dead() -> bool:
	return _is_dead


func is_alive_and_standing() -> bool:
	return not _is_downed and not _is_dead and _current_health > 0.0


func get_bleedout_remaining() -> float:
	return _bleedout_remaining


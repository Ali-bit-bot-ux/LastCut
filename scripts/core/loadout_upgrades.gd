class_name LoadoutUpgrades
extends RefCounted
## Turns bought equipment into numbers of the current mission. Every function starts from base values,
## so calling it again never stacks a bonus.

const MAG_BONUS: int = 4
const STEP_NOISE_MULTIPLIER: float = 0.75
const VEST_HEALTH: float = 25.0
const HACK_TIME_MULTIPLIER: float = 0.65
const BLEEDOUT_SEC: float = 30.0
const META_BASE: StringName = &"loadout_base_value"


static func has(story: StoryState, id: StringName) -> bool:
	return story != null and story.has_upgrade(id)


static func get_step_noise_multiplier(story: StoryState) -> float:
	return STEP_NOISE_MULTIPLIER if has(story, UpgradeCatalog.QUIET_SHOES) else 1.0


static func apply_magazine(story: StoryState, op: PlayerCharacter) -> void:
	var combat: CombatController = op.get_combat()
	if combat != null and has(story, UpgradeCatalog.EXTENDED_MAGS):
		combat.set_magazine_capacity(roundi(_base(combat, float(combat.mag_capacity))) + MAG_BONUS)


## `plan_bonus` is the health the chosen approach has already added.
static func apply_vest(story: StoryState, op: PlayerCharacter, plan_bonus: float) -> void:
	if op.profile != null and op.get_health() != null and has(story, UpgradeCatalog.HEAVY_VEST):
		op.get_health().configure(op.profile.max_health + plan_bonus + VEST_HEALTH, true, BLEEDOUT_SEC)


## Panels, electronic doors and everything that is cracked like a safe, anywhere below `node`.
static func apply_hacking(story: StoryState, node: Node) -> void:
	if not has(story, UpgradeCatalog.FAST_HACK):
		return
	if node is TimedInteractable:
		var timed: TimedInteractable = node as TimedInteractable
		timed.hack_duration = _base(timed, timed.hack_duration) * HACK_TIME_MULTIPLIER
	elif node is BonusSafeInteractable:
		var safe: BonusSafeInteractable = node as BonusSafeInteractable
		safe.victor_crack_duration = _base(safe, safe.victor_crack_duration) * HACK_TIME_MULTIPLIER
	for child: Node in node.get_children():
		apply_hacking(story, child)


static func _base(object: Object, current: float) -> float:
	if not object.has_meta(META_BASE):
		object.set_meta(META_BASE, current)
	return object.get_meta(META_BASE) as float

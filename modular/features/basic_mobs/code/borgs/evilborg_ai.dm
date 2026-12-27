// baseline
/datum/ai_controller/basic_controller/evilborgs
	behavior_tree_json = "modular/features/basic_mobs/code/borgs/evilborgs.bt.json"
	blackboard = list(
		BB_TARGETING_STRATEGY = /datum/targeting_strategy/basic,
		BB_TARGET_MINIMUM_STAT = HARD_CRIT,
		BB_REINFORCEMENTS_SAY = "Engaging hostile protocols!",
	)

	ai_movement = /datum/ai_movement/basic_avoidance

// burst shots
/datum/ai_controller/basic_controller/evilborgs/burst
	behavior_tree_json = "modular/features/basic_mobs/code/borgs/burst.bt.json"
	blackboard = list(
		BB_TARGETING_STRATEGY = /datum/targeting_strategy/basic,
		BB_TARGET_MINIMUM_STAT = HARD_CRIT,
		BB_REINFORCEMENTS_SAY = "Engaging hostile protocols!",
	)

	ai_movement = /datum/ai_movement/basic_avoidance

// normal shots
/datum/ai_controller/basic_controller/evilborgs/ranged
	behavior_tree_json = "modular/features/basic_mobs/code/borgs/ranged.bt.json"
	blackboard = list(
		BB_TARGETING_STRATEGY = /datum/targeting_strategy/basic,
		BB_TARGET_MINIMUM_STAT = HARD_CRIT,
		BB_REINFORCEMENTS_SAY = "Engaging hostile protocols!",
	)

	ai_movement = /datum/ai_movement/basic_avoidance

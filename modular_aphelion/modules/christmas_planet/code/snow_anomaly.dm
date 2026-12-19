/// One layer comes away per breath if enough riders hit it before the snow returns.
/obj/structure/christmas_snow_anomaly
	name = "suspicious snowdrift"
	desc = "Do snowdrifts usually move?"
	icon = 'modular_aphelion/modules/christmas_planet/icons/anomaly.dmi'
	icon_state = "drift"
	pixel_x = -48
	pixel_y = -12
	layer = ABOVE_MOB_LAYER
	anchored = TRUE
	density = FALSE
	light_range = 9
	light_power = 0.48
	light_color = "#a7dfff"
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | LAVA_PROOF | ACID_PROOF
	/// Village wind controller and permanent floor art.
	var/obj/effect/abstract/wind_breeze/christmas_planet/breeze
	/// The etching stays when the anomaly melts.
	var/obj/effect/christmas_snowflake/etching
	/// The anomaly remains dormant while its smaller form is out.
	var/obj/structure/christmas_snowman/snowman
	/// The twelve faster phrases follow the six slow ones. Times are in seconds.
	var/static/list/score
	/// One mixer session covers both recordings and every repeated phrase.
	var/datum/item_music_source/christmas_planet/stream = new
	/// Start of the current recording in world time, adjusted for repeated phrases.
	var/music_epoch
	/// Zero when asleep.
	var/phase = 0
	/// Six layers per phase.
	var/snow = 0
	/// Distinct riders in the current volley.
	var/list/hits = list()
	/// Alternate cries on scoring impacts, even across volleys with one rider.
	var/soft_cry_next = FALSE
	/// Distinct hits needed for this volley, set when the whirlwinds appear.
	var/required_hits = 1
	/// The local practice world always needs one hit and never awards medals.
	var/practice = FALSE
	/// Attack stage and telegraph visible to riders.
	var/stage
	/// Next stage transition, in deciseconds.
	var/deadline
	/// Absolute timings keep processing jitter from accumulating across the song.
	var/slam_at
	/// Mid-orbit musical cue.
	var/reverse_at
	/// Extra passes through the launch music while the volley still needs hits.
	var/spin_repeats = 0
	/// End of this breath, including the last rider's landing.
	var/round_end
	/// Beginning of the current stage, used for moving columns and wind pulses.
	var/stage_start
	/// How many gusts or impacts have fired this stage.
	var/beat
	/// The flakes lead the shove so riders can read its direction.
	var/wind_rising = FALSE
	/// Opening volleys and retaliations lock onto a tile at the start of the windup.
	var/list/snowballs = list()
	/// Remaining wind directions per rider, one tile per fast processing tick.
	var/list/shoves = list()
	/// Return to sleep after twenty seconds with no visitors.
	var/abandoned
	/// Direction of the leading updraft, rotated after every attempt.
	var/heading
	/// Sign of the rotation when wind changes course.
	var/rotation
	/// Includes missed volleys so a retry changes the routes.
	var/attempt
	/// Last tree position update.
	var/last_step
	/// Moving Vinde updrafts.
	var/list/columns = list()
	/// Riders in updrafts, orbits or flights toward the core.
	var/list/lifts = list()
	/// Sweeping trees, unrelated to the ones outside the clearing.
	var/list/trees = list()
	/// Ground shadows that turn into recoverable snow.
	var/list/falls = list()
	/// Low whirlwinds for this volley, including spent orbits still carrying riders.
	var/list/whirls = list()
	/// A harmless snowball demonstrates the moving trees' deflections.
	var/obj/effect/temp_visual/christmas_example/example
	var/pitches = 0
	/// Riders who caught loose snow to fill their sails.
	var/list/powder = list()
	/// Everyone hearing the encounter, including lifted players.
	var/list/listeners = list()

/obj/structure/christmas_snow_anomaly/Initialize(mapload, obj/effect/abstract/wind_breeze/christmas_planet/weather)
	. = ..()
	breeze = weather
	if(!breeze)
		return INITIALIZE_HINT_QDEL
	if(!score)
		score = json_decode(file2text('modular_aphelion/modules/christmas_planet/breaths.json'))
	etching = new(loc)

/obj/structure/christmas_snow_anomaly/Destroy()
	reset_clearing()
	QDEL_NULL(etching)
	if(breeze?.giant == src)
		breeze.giant = null
	breeze = null
	return ..()

/obj/structure/christmas_snow_anomaly/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(. || !istype(user) || !user.can_perform_action(src))
		return
	if(snowman || !alpha)
		return TRUE
	if(phase)
		repel(user)
		return TRUE
	name = "snow anomaly"
	desc = "A shell of packed snow spins around a flickering core. It looks quite hungry."
	snow = 6
	phase = 1
	attempt = 0
	soft_cry_next = FALSE
	last_step = world.time
	abandoned = world.time + 20 SECONDS
	plant_tree()
	plant_tree()
	begin_breath(world.time, TRUE)
	stream.start_score(src, item_music_catalog(by_id = TRUE))
	START_PROCESSING(SSfastprocess, src)
	return TRUE

/obj/structure/christmas_snow_anomaly/attacked_by(obj/item/attacking_item, mob/living/user, list/modifiers, list/attack_modifiers)
	if(!phase || !alpha)
		return ..()
	repel(user)
	return ATTACK_FAILED

/obj/structure/christmas_snow_anomaly/proc/repel(mob/living/user)
	var/direction = get_dir(src, user) || SOUTH
	new /obj/effect/temp_visual/christmas_puff(loc, direction)
	push_player(user, direction, 4)

/// The original throw is still finalizing. Move the incoming item back along
/// its path without starting another throw or applying any more impact damage.
/obj/structure/christmas_snow_anomaly/hitby(atom/movable/hit_by, skipcatch, hitpush, blocked, datum/thrownthing/throwingdatum)
	if(!phase || !alpha || !isitem(hit_by) || hit_by.anchored || hit_by.loc != loc || throwingdatum?.thrownthing != hit_by)
		return ..()
	var/turf/origin = throwingdatum.starting_turf
	new /obj/effect/temp_visual/christmas_puff(loc, get_dir(src, origin))
	for(var/turf/open/next in get_line(loc, origin))
		if(next == loc)
			continue
		var/turf/open/current = hit_by.loc
		if(get_dist(current, next) != 1 || !current.wind_path_to(next) || next.is_blocked_turf(exclude_mobs = TRUE))
			break
		if(!hit_by.Move(next, get_dir(current, next), DELAY_TO_GLIDE_SIZE(0.08 SECONDS)) || hit_by.loc != next)
			break
	return TRUE

/obj/structure/christmas_snow_anomaly/proc/reset_clearing(keep_music = FALSE)
	STOP_PROCESSING(SSfastprocess, src)
	QDEL_NULL(snowman)
	shoves.Cut()
	QDEL_LIST(snowballs)
	QDEL_LIST(columns)
	QDEL_LIST(lifts)
	QDEL_LIST(bank_flights)
	tree_grace.Cut()
	QDEL_LIST(whirls)
	QDEL_NULL(example)
	QDEL_LIST(trees)
	QDEL_LIST(falls)
	clear_powder()
	hits.Cut()
	update_players(list())
	if(!keep_music)
		stream.stop_track()
	phase = 0
	stage = null
	name = initial(name)
	desc = initial(desc)
	reset_pose()
	alpha = 255

/datum/item_music_source/christmas_planet
	// Carry the score three tiles past the snowbanks without enlarging the fight.
	area_type = /area/christmas_planet
	area_radius = 12

/datum/item_music_source/christmas_planet/panel_volume(volume)
	return ..() * 0.25

/datum/item_music_source/christmas_planet/add_start_fields(list/start)
	var/list/cue = list("part" = playlist_index, "session" = session_id)
	if(playlist_index == 1)
		var/obj/structure/christmas_snow_anomaly/giant = device
		var/list/phrases = giant.score["first"]
		cue["nextUrl"] = playlist[2]["url"]
		cue["warmAt"] = phrases[length(phrases)][1]
	start["snowMusic"] = cue

/// Both recordings must match the order of the cue sheet.
/datum/item_music_source/christmas_planet/proc/start_score(obj/structure/christmas_snow_anomaly/giant, list/ids)
	var/list/selection = ids["boss_battle"]
	var/list/order = selection?["tracks"]
	if(length(order) != 2 || order[1] != ids["boss_phase_1"] || order[2] != ids["boss_phase_2"])
		return FALSE
	return start_track(giant, selection)

/// A recording may end on a missed volley. Only the fight can decide whether to advance.
/datum/item_music_source/christmas_planet/advance_playlist(now)
	return

/// Translate the encounter clock to the mixer's wall clock, including a late processing tick.
/datum/item_music_source/christmas_planet/proc/seek_phrase(index, epoch)
	if(!track)
		return
	playlist_index = index
	begin_track(playlist[index], REALTIMEOFDAY - (world.time - epoch))

/obj/structure/christmas_snow_anomaly/proc/update_players(list/players)
	var/list/departed = listeners - players
	for(var/mob/living/player as anything in departed)
		UnregisterSignal(player, list(COMSIG_MOB_CLICKON, COMSIG_MOB_KEYDOWN, COMSIG_MOB_CLIENT_PRE_LIVING_MOVE))
		shoves -= player
		qdel(meters[player])
		meters -= player
		set_powder(player, FALSE)
		tree_grace -= player
		if((player.loc in lifts) || (player.loc in bank_flights))
			qdel(player.loc)
	for(var/mob/living/player as anything in players - listeners)
		RegisterSignal(player, COMSIG_MOB_CLICKON, PROC_REF(on_click))
		RegisterSignal(player, COMSIG_MOB_KEYDOWN, PROC_REF(on_key))
		RegisterSignal(player, COMSIG_MOB_CLIENT_PRE_LIVING_MOVE, PROC_REF(against_wind))
	if((stage == "spin" || stage == "recover") && (length(departed) || !length(listeners)) && length(players))
		scale_volley(players)
	listeners = players

/obj/structure/christmas_snow_anomaly/proc/on_click(mob/living/player, atom/aimed_at, list/modifiers)
	SIGNAL_HANDLER
	if(modifiers[LEFT_CLICK] && release_rider(player))
		return COMSIG_MOB_CANCEL_CLICKON

/obj/structure/christmas_snow_anomaly/proc/on_key(mob/living/player, key)
	SIGNAL_HANDLER
	if(key == "Space")
		release_rider(player)

/// Allow sidesteps, including perpendicular diagonals, without fighting the forced glide.
/obj/structure/christmas_snow_anomaly/proc/against_wind(mob/living/player, turf/destination, direction)
	SIGNAL_HANDLER
	var/datum/christmas_shove/shove = shoves[player]
	if(!shove || !isturf(player.loc))
		return
	var/wind = shove.steps[1]
	if((direction & REVERSE_DIR(wind)) && !(direction & wind))
		return COMSIG_MOB_CLIENT_BLOCK_PRE_LIVING_MOVE

/obj/structure/christmas_snow_anomaly/proc/release_rider(mob/living/player)
	if(player.stat != STABLE || player.incapacitated)
		return FALSE
	if(player.loc in bank_flights)
		var/obj/effect/christmas_flight/flight = player.loc
		return flight.try_return(player)
	if(stage != "spin" || world.time >= deadline || !(player.loc in lifts))
		return FALSE
	var/obj/effect/christmas_lift/ride = player.loc
	if(ride.rider != player || !ride.whirl || ride.launched)
		return FALSE
	ride.launch()
	return TRUE

/obj/structure/christmas_snow_anomaly/proc/begin_breath(start, restart_music)
	attempt++
	shoves.Cut()
	hits.Cut()
	clear_powder()
	var/part = phase == 1 ? "first" : "second"
	var/list/rows = score[part]
	var/index = (phase == 3 ? 13 : 7) - snow
	var/list/marks = rows[index]
	if(restart_music)
		music_epoch = start - marks[1] SECONDS
		stream.seek_phrase(phase == 1 ? 1 : 2, music_epoch)
	slam_at = music_epoch + marks[2] SECONDS
	reverse_at = music_epoch + marks[3] SECONDS
	var/end_time = index < length(rows) ? rows[index + 1][1] : score[phase == 1 ? "switch_at" : "reveal_at"]
	round_end = music_epoch + end_time SECONDS
	heading = turn(EAST, -45 * ((attempt * 3 + FLOOR(attempt / 3, 1) + phase - 2) % 8))
	rotation = attempt % 3 ? -45 : 45
	stage = "sweep"
	stage_start = start
	beat = 0
	wind_rising = FALSE
	deadline = slam_at - (phase == 1 ? 4 : phase == 2 ? 3.25 : 2.6) SECONDS
	pose()

/obj/structure/christmas_snow_anomaly/process(seconds_per_tick)
	var/list/players = list()
	for(var/mob/living/player in SSmobs.clients_by_zlevel[z])
		if(player.stat != STABLE)
			continue
		if((player.loc in lifts) || (player.loc in bank_flights) || (isturf(player.loc) && get_dist(src, player) <= 9 && get_area(player) == loc.loc))
			players += player
	. = advance(players)
	refresh_displays()

/obj/structure/christmas_snow_anomaly/proc/throw_snowballs(list/players)
	var/list/targets = list()
	for(var/mob/living/player as anything in players)
		if(can_ride(player))
			targets |= player.loc
	if(length(targets))
		playsound(src, 'sound/items/handling/materials/snow_pick_up.ogg', 55, TRUE, falloff_distance = stream.area_radius)
	for(var/turf/aim as anything in targets)
		snowballs += new /obj/effect/christmas_snowball(loc, aim)

/obj/structure/christmas_snow_anomaly/proc/advance_snowballs(now = world.time)
	for(var/obj/effect/christmas_snowball/ball as anything in snowballs)
		var/progress = (now - ball.launch_at) / ball.travel
		if(progress <= 0)
			continue
		var/last = length(ball.path)
		var/limit = round(min(progress, 1) * last)
		var/turf/open/impact
		while(!impact && ball.checked < limit)
			var/turf/open/previous = ball.checked ? ball.path[ball.checked] : loc
			ball.checked++
			var/turf/open/next = ball.path[ball.checked]
			if(!istype(previous) || !previous.wind_path_to(next) || next.is_blocked_turf(exclude_mobs = TRUE))
				impact = previous
				break
			for(var/mob/living/victim in next)
				if(!(victim in listeners) || !can_ride(victim))
					continue
				if(!(victim in shoves))
					victim.apply_christmas_chill()
					push_player(victim, get_dir(src, victim) || SOUTH, 2)
				impact = next
				break
			if(ball.checked == last)
				impact = next
		if(impact)
			new /obj/effect/temp_visual/christmas_rebound(impact, vector(0, 0), 8)
			playsound(impact, 'modular_aphelion/modules/christmas_planet/sound/snow_hit.ogg', 44, TRUE, extrarange = SHORT_RANGE_SOUND_EXTRARANGE, falloff_distance = 2)
			snowballs -= ball
			qdel(ball)

/obj/structure/christmas_snow_anomaly/proc/crosswind(list/players, direction, steps, impact_at)
	if(world.time < impact_at - 0.8 SECONDS)
		return
	if(!wind_rising)
		wind_rising = TRUE
		playsound(src, 'modular_aphelion/modules/christmas_planet/sound/crosswind.ogg', 47, FALSE, falloff_distance = stream.area_radius)
		breeze.blow_snow(breeze.nearby_snow(players), 2, direction, 1.3 SECONDS)
		for(var/obj/structure/flora/tree/pine/pine in range(14, src))
			pine.bend_in_wind(direction, 5)
	if(world.time < impact_at)
		return
	wind_rising = FALSE
	beat++
	var/turf/open/center = loc
	if(istype(center))
		center.cast_wind("gust", get_ranged_target_turf(src, direction, 7))
	for(var/mob/living/player as anything in players)
		push_player(player, direction, steps)

/obj/structure/christmas_snow_anomaly/proc/advance(list/players)
	update_players(players)
	if(length(players))
		abandoned = world.time + 20 SECONDS
	else if(world.time >= abandoned)
		reset_clearing()
		return PROCESS_KILL
	move_trees()
	if(length(snowballs))
		advance_snowballs()
	if(stage == "sweep")
		if(!beat)
			beat++
			if(world.time < stage_start + 0.5 SECONDS)
				throw_snowballs(players)
		if(beat <= 2)
			// Leave room to dodge the volley and finish both recoil steps before the gust.
			var/delay = beat == 1 ? max(1.5 SECONDS, (deadline - stage_start) * 0.34) : max(2.3 SECONDS, (deadline - stage_start) * 0.76)
			crosswind(players, turn(heading, -135 + 2 * rotation * (beat - 1)), phase + 1, stage_start + delay)
	if(stage == "raise")
		var/progress = clamp((world.time - stage_start) / (deadline - stage_start), 0, 1)
		for(var/obj/effect/temp_visual/wind_vortex/column/christmas_planet/column as anything in columns)
			if(!QDELETED(column))
				column.drift(progress, deadline - stage_start)
		if(phase == 3 && !beat)
			crosswind(players, turn(heading, 2 * rotation - 135), 2, stage_start + 0.65 SECONDS)
	if(stage == "slam" && phase > 1 && !beat && world.time >= deadline - 0.25 SECONDS)
		beat++
		shockwave(players)
	if(stage == "spin")
		if(world.time >= stage_start + 0.35 SECONDS + pitches * 1.55 SECONDS && length(trees))
			pitch_snow(pitches % length(trees) + 1)
			pitches++
		if(!beat && world.time >= reverse_at)
			beat++
			breeze.blow_snow(breeze.nearby_snow(players), 0.9, turn(heading, -135), 0.8 SECONDS)
			playsound(src, 'modular_aphelion/modules/christmas_planet/sound/crosswind.ogg', 38, TRUE, falloff_distance = stream.area_radius)
	for(var/obj/effect/christmas_lift/ride as anything in lifts)
		ride.advance()
	for(var/mob/living/player as anything in players)
		if(!can_ride(player) || (player in hits) || tree_contact(player))
			continue
		if(stage == "raise")
			for(var/obj/effect/temp_visual/wind_vortex/column/christmas_planet/column as anything in columns)
				if(QDELETED(column) || get_dist(column, player) > 1)
					continue
				var/turf/open/foot = column.loc
				if(istype(foot) && foot.wind_path_to(player.loc))
					new /obj/effect/christmas_lift(player.loc, player, src, null, null, column)
					break
		if(stage == "spin")
			// A direct hit must carry the rider clear before the pile can refill their sail.
			if(!(player in powder) && !(player in shoves))
				for(var/obj/effect/christmas_fall/fall as anything in falls)
					if(get_dist(player, fall) <= 1)
						set_powder(player)
						break
			if(player in powder)
				catch_wind(player)
	if(world.time >= deadline)
		. = next_stage(players)
	advance_shoves()

/obj/structure/christmas_snow_anomaly/proc/next_stage(list/players)
	// Replay just the launch passage. Keep riders, spent funnels and partial hits intact.
	if(stage == "spin" && length(hits) < required_hits && spin_repeats < (phase == 1 ? 2 : 1))
		var/passage = deadline - stage_start
		// Later phases repeat just the last half, keeping the recovery and next slam on cue.
		if(phase > 1)
			passage *= 0.5
		spin_repeats++
		stage_start = deadline
		deadline += passage
		round_end += passage
		reverse_at += passage
		music_epoch += passage
		stream.seek_phrase(phase == 1 ? 1 : 2, music_epoch)
		beat = 0
		pitches = 0
		return
	stage_start = deadline
	beat = 0
	switch(stage)
		if("sweep")
			QDEL_LIST(snowballs)
			call_updrafts()
		if("raise")
			QDEL_LIST(columns)
			shockwave(players)
			stage = "slam"
			deadline += (phase == 1 ? 0.85 : phase == 2 ? 1.35 : 0.95) SECONDS
		if("slam")
			QDEL_LIST(lifts)
			stage = "scatter"
			deadline += (phase == 1 ? 2.7 : phase == 2 ? 1.7 : 1.45) SECONDS
			var/list/targets = list()
			for(var/mob/living/player as anything in players)
				if(isturf(player.loc))
					targets |= player.loc
			if(phase > 1)
				for(var/side in list(-45, 135))
					var/direction = turn(heading, side)
					targets |= get_ranged_target_turf(src, direction, ISDIAGONALDIR(direction) ? 4 : 5)
			for(var/turf/target as anything in targets)
				falls += new /obj/effect/christmas_fall(target, deadline - world.time)
		if("scatter")
			stage = "spin"
			spin_repeats = 0
			scale_volley(players, opening = TRUE)
			deadline = round_end - (phase == 1 ? 0.5 : 1.5) SECONDS
			pitches = 0
			start_whirls()
			// Simultaneous icicles share one crash, regardless of crowd size.
			if(length(falls))
				playsound(src, 'modular_aphelion/modules/christmas_planet/sound/ice_crash.ogg', 59, TRUE, falloff_distance = stream.area_radius)
			for(var/obj/effect/christmas_fall/fall as anything in falls)
				fall.land()
			for(var/mob/living/player as anything in players)
				if(can_ride(player))
					ice_blast(player)
		if("spin")
			stage = "recover"
			clear_powder()
			deadline = round_end
			QDEL_NULL(example)
			for(var/obj/effect/christmas_lift/ride as anything in lifts)
				if(!ride.launched)
					qdel(ride)
					continue
				// Let a last-second bank land without shifting the next music cue.
				var/vector/end = ride.shot.nodes[length(ride.shot.nodes)]
				deadline = max(deadline, ride.started + end.z)
				ride.whirl = null
			QDEL_LIST(whirls)
			QDEL_LIST(falls)
		if("recover")
			QDEL_LIST(lifts)
			if(!snow)
				if(phase == 3)
					finish()
					return PROCESS_KILL
				phase++
				snow = 6
				if(phase == 3)
					plant_tree()
			begin_breath(round_end, length(hits) < required_hits || (phase == 2 && snow == 6))
			return
	pose()

/obj/structure/christmas_snow_anomaly/proc/can_ride(mob/living/player)
	return isopenturf(player.loc) && !player.buckled && !player.anchored && !player.throwing && !player.incapacitated

/// Start with one hit per pair of active riders. Late arrivals can't raise the
/// target. If riders leave, keep every hit and only trim an unreachable target.
/obj/structure/christmas_snow_anomaly/proc/scale_volley(list/players, opening = FALSE)
	if(!opening && (required_hits == 1 || length(hits) >= required_hits))
		return
	var/possible = length(hits)
	var/present = FALSE
	for(var/mob/living/player as anything in players)
		// The arena roster includes riders in flight. A brief stun or throw during
		// the volley shouldn't lower the target when another rider leaves.
		if(player.client?.is_afk() || player.buckled || player.anchored || (opening && player.incapacitated))
			continue
		present = TRUE
		if(!(player in hits))
			possible++
		if(!opening && possible >= required_hits)
			return
	if(opening)
		required_hits = practice ? 1 : clamp(CEILING(possible / 2, 1), 1, 4)
	else if(present)
		required_hits = possible
		if(length(hits) == required_hits)
			break_layer()

/obj/structure/christmas_snow_anomaly/proc/tree_contact(mob/living/player)
	if(tree_safe(player))
		return FALSE
	var/obj/effect/christmas_spinner/tree = tree_near(player)
	if(!tree)
		return FALSE
	if(stage == "spin" && (player in powder))
		return catch_wind(player, tree)
	return christmas_fling(player, encounter = src)

/// Only the wind from an icicle can carry a rider into a rim bank.
/datum/christmas_shove
	var/list/steps = list()
	var/ice = FALSE

/// Store directions so a rider can steer between gust steps.
/// Radial bursts follow the rounded distance along the original ray.
/obj/structure/christmas_snow_anomaly/proc/push_player(mob/living/player, direction, distance, radial_angle)
	if(!can_ride(player))
		return
	var/turf/start = player.loc
	var/turf/previous = start
	var/datum/christmas_shove/shove = new
	shove.ice = !isnull(radial_angle)
	for(var/i in 1 to distance)
		if(shove.ice)
			var/turf/next = locate(start.x + round(i * cos(radial_angle), 1), start.y + round(i * sin(radial_angle), 1), z)
			if(next == previous)
				continue
			direction = get_dir(previous, next)
			previous = next
		shove.steps += direction
	shoves[player] = shove

/// Take one step even on a late tick. Recheck airflow, obstacles and catches
/// on the live map before letting the player continue on the next beat.
/obj/structure/christmas_snow_anomaly/proc/advance_shoves()
	for(var/mob/living/player as anything in shoves)
		var/datum/christmas_shove/shove = shoves[player]
		if(!(player in listeners) || !can_ride(player) || !wind_step(player, shove.steps[1], shove.ice) || length(shove.steps) == 1)
			shoves -= player
			continue
		shove.steps.Cut(1, 2)

/obj/structure/christmas_snow_anomaly/proc/wind_step(mob/living/player, direction, ice)
	var/turf/open/ground = player.loc
	var/turf/open/next = get_step(ground, direction)
	if(!istype(next) || !ground.wind_path_to(next) || next.is_blocked_turf())
		return FALSE
	if(ice)
		var/radius = get_dist_euclidean(src, next)
		if(radius >= 9 && radius > get_dist_euclidean(src, ground) && christmas_fling(player, encounter = src))
			return FALSE
	if(next.loc != loc.loc || get_dist(src, next) > 9)
		return FALSE
	if(!player.Move(next, direction, DELAY_TO_GLIDE_SIZE(SSfastprocess.wait)) || player.loc != next)
		return FALSE
	return (player in hits) || (!tree_contact(player) && !catch_wind(player))

/// Resolve all shadows against the original position before the first shove.
/obj/structure/christmas_snow_anomaly/proc/ice_blast(mob/living/player)
	var/obj/effect/christmas_fall/nearest
	var/distance
	for(var/obj/effect/christmas_fall/fall as anything in falls)
		var/range_squared = (player.x - fall.x) ** 2 + (player.y - fall.y) ** 2
		if(range_squared <= fall.blast_radius ** 2 && (!nearest || range_squared < distance))
			nearest = fall
			distance = range_squared
	if(!nearest)
		return
	var/atom/source = nearest
	if(!distance)
		set_powder(player, FALSE)
		player.Knockdown(1 SECONDS)
		player.apply_christmas_chill()
		source = src
	var/angle = player.loc == source.loc ? 0 : arctan(player.x - source.x, player.y - source.y)
	push_player(player, NONE, distance < 1.5 ** 2 ? 5 : 4, angle)

/obj/structure/christmas_snow_anomaly/proc/call_updrafts()
	stage = "raise"
	playsound(src, 'modular_aphelion/modules/christmas_planet/sound/updraft.ogg', 46, TRUE, falloff_distance = stream.area_radius)
	deadline = slam_at
	var/list/offsets = phase == 1 ? list(0, 2, 4, 6) : list(0, 3, phase == 2 ? 5 : 6)
	for(var/i in 1 to length(offsets))
		var/direction = turn(heading, -45 * offsets[i])
		var/radius = phase == 1 ? 6 : 7
		var/turf/start = get_ranged_target_turf(src, direction, ISDIAGONALDIR(direction) ? 5 : radius)
		var/end_direction = turn(direction, i % 2 ? rotation : -rotation)
		var/turf/end = get_ranged_target_turf(src, end_direction, ISDIAGONALDIR(end_direction) ? 4 : 5)
		var/obj/effect/temp_visual/wind_vortex/column/christmas_planet/column = new(start)
		column.start = start
		column.destination = end
		columns += column

/obj/structure/christmas_snow_anomaly/proc/shockwave(list/players)
	new /obj/effect/temp_visual/christmas_wave(loc)
	playsound(src, 'modular_aphelion/modules/christmas_planet/sound/whirl_launch.ogg', 49, TRUE, frequency = 32000, falloff_distance = stream.area_radius)
	for(var/mob/living/player as anything in players)
		push_player(player, get_dir(src, player) || SOUTH, 4)

/// Accept only a live flight owned by this encounter. Keep the rider's hit
/// through transfers, interruptions and re-entry until the next phrase.
/obj/structure/christmas_snow_anomaly/proc/impact(obj/effect/christmas_lift/ride)
	if((stage != "spin" && stage != "recover") || !(ride in lifts) || ride.target != src || !ride.launched || ride.shot?.finish != "hit")
		return
	var/mob/living/player = ride.rider
	if(!(player in listeners) || player.loc != ride || player.stat != STABLE || (player in hits))
		return
	hits += player
	set_powder(player, FALSE)
	if(ride.whirl && !ride.whirl.spent)
		ride.whirl.spent = TRUE
		ride.whirl.invisibility = INVISIBILITY_ABSTRACT
	// The carrier has reached its landing tile. Mark it through the 0.55s recoil.
	if(alpha)
		snowballs += new /obj/effect/christmas_snowball(loc, ride.loc, 0.65 SECONDS)
	if(length(hits) > required_hits)
		return
	for(var/direction in GLOB.cardinals)
		var/turf/edge = get_step(src, direction)
		edge.lift_wind_debris(direction, 3, "snow")
	if(soft_cry_next)
		playsound(src, 'modular_aphelion/modules/christmas_planet/sound/shell_hurt_soft.ogg', 70, TRUE, frequency = get_rand_frequency_low_range(), falloff_distance = stream.area_radius)
	else
		playsound(src, 'modular_aphelion/modules/christmas_planet/sound/shell_hurt.ogg', 70, TRUE, falloff_distance = stream.area_radius)
	soft_cry_next = !soft_cry_next
	if(length(hits) < required_hits)
		recoil()
		return
	break_layer()

/obj/structure/christmas_snow_anomaly/proc/break_layer()
	snow--
	if(!snow && phase == 3)
		QDEL_LIST(snowballs)
		alpha = 0
		reset_pose()
		new /obj/effect/temp_visual/christmas_wave(loc)
	else
		pose()
		recoil()

/obj/structure/christmas_snow_anomaly/proc/finish()
	var/list/winners = list()
	if(!practice)
		// Include onlookers out to the edge of the music without scaling the fight for them.
		for(var/mob/living/visitor in listeners | SSmobs.clients_by_zlevel[z])
			var/turf/ground = get_turf(visitor)
			if(visitor.stat != DEAD && istype(ground?.loc, /area/christmas_planet) && get_dist(src, ground) <= stream.area_radius)
				winners += visitor
	reset_clearing(keep_music = TRUE)
	alpha = 0
	snowman = new(loc, src, winners)

/// Keep Vinde's airflow and sound. Ribbons of loose flakes mark the lift.
/obj/effect/temp_visual/wind_vortex/column/christmas_planet
	duration = 5 SECONDS
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	animate_movement = NO_STEPS
	plane = ABOVE_LIGHTING_PLANE
	pixel_y = -5
	/// Start and end of the flight across the snowflake.
	var/turf/start
	/// Last tile reached when the giant slams.
	var/turf/destination

/obj/effect/temp_visual/wind_vortex/column/christmas_planet/spin_up(turf/open/center)
	..()
	color = null
	add_overlay(mutable_appearance('modular_aphelion/modules/christmas_planet/icons/rising_snow.dmi', "rise"))

/obj/effect/temp_visual/wind_vortex/column/christmas_planet/proc/drift(progress, travel_time)
	var/ahead = min(1, progress + SSfastprocess.wait / travel_time)
	var/dx = destination.x - start.x
	var/dy = destination.y - start.y
	// Replacing a running glide can replay the last step after a tile crossing.
	// End just that track before rebasing so the Vinde fade keeps running.
	animate(src, tag = "christmas_glide")
	christmas_rebase(src, locate(start.x + round(progress * dx, 1), start.y + round(progress * dy, 1), z))
	var/px = round((start.x + ahead * dx - x) * ICON_SIZE_X, 1)
	var/py = round((start.y + ahead * dy - y) * ICON_SIZE_Y, 1)
	animate(src, pixel_w = px, pixel_z = py, time = SSfastprocess.wait, tag = "christmas_glide")

#define WATER_HEIGH_DIFFERENCE_SOUND_CHANCE 50
#define WATER_HEIGH_DIFFERENCE_DELTA_SPLASH 7 //Delta needed for the splash effect to be made in 1 go

#define REQUIRED_EVAPORATION_PROCESSES ((80 SECONDS) / LIQUID_STEP_INTERVAL) // @mod WAS: #define REQUIRED_EVAPORATION_PROCESSES 80
#define EVAPORATION_CHANCE 30

/// Portion (out of 1) of reagents that are lost during the transfer from a mop/towel to a container.
#define SQUEEZING_DISPERSAL_RATIO 0.75

/// SSliquids fires per liquid fire run. It fires every second, so a fire run comes every 4 seconds.
#define REQUIRED_FIRE_PROCESSES ((4 SECONDS) / LIQUID_STEP_INTERVAL) // @mod WAS: #define REQUIRED_FIRE_PROCESSES 4
/// Power per unit a liquid mix must beat to burn. It sits low enough that weak drinks, at power 2, still light.
#define REQUIRED_FIRE_POWER_PER_UNIT 1
/// Share of a liquid mix that must be flammable for it to burn. Non-flammables smother a fire once they are half the mix.
#define REQUIRED_FIRE_FLAMMABLE_SHARE 0.5

// A liquid fire reaches a state only with both the power per unit and the flammable units listed for it.
// Power per unit caps how fierce the mix burns. The flammable units left shrink the fire as it burns out.
#define LIQUID_FIRE_POWER_MILD 2.5
#define LIQUID_FIRE_POWER_MEDIUM 4.5
#define LIQUID_FIRE_POWER_HUGE 6
#define LIQUID_FIRE_POWER_INFERNO 7.5
#define LIQUID_FIRE_UNITS_MILD 1.5
#define LIQUID_FIRE_UNITS_MEDIUM 3
#define LIQUID_FIRE_UNITS_HUGE 6
#define LIQUID_FIRE_UNITS_INFERNO 8

// Units of a reagent a burning tile uses up per fire run.
/// Fuels and strong spirits: 30 units on one tile burn out in a minute.
#define LIQUID_FIRE_BURNRATE_VOLATILE 2
/// Beer, wine and weak cocktails: 30 units on one tile flare out in about half a minute.
#define LIQUID_FIRE_BURNRATE_WEAK 4
/// Oils: 30 units on one tile burn for about ten minutes.
#define LIQUID_FIRE_BURNRATE_HEAVY 0.2
/// Tar: slower than oil, so 30 units on one tile burn for about twenty minutes.
#define LIQUID_FIRE_BURNRATE_TAR 0.1
// @mod ADDITION START

/// Heat in joules per unit of fuel and per point of liquid_fire_power. A 2 u dose of welding fuel can
/// release 100 kJ into the air every four seconds.
#define LIQUID_FIRE_HEAT 5000
// @mod ADDITION END

/// Temperature a huge liquid fire exposes its tile to. The states below it run cooler.
#define LIQUID_FIRE_TEMPERATURE_HUGE 700
/// Temperature a liquid inferno exposes its tile to.
#define LIQUID_FIRE_TEMPERATURE_INFERNO 1000

/// Visual offset of the 48x48 fire art on both axes, centring it on its tile.
#define LIQUID_FIRE_PIXEL_OFFSET (-8)
/// Fire holders of each kind SSliquids keeps for reuse once their tiles stop burning: a 17x17 pool's worth.
#define LIQUID_FIRE_HOLDER_POOL_SIZE 300
/// How long a tile's ignite plays (25 frames of 0.4 ds). Its smoke starts when the ignite ends.
#define LIQUID_FIRE_IGNITE_TIME (1 SECONDS)

// Burning tiles light the floor one 2x2 block at a time: one light per block, at the centre of its burning tiles.
/// Light power of a burning block with big flames and no burning block around it.
#define LIQUID_FIRE_BLOCK_POWER 1.2
/// A block's power is divided by (1 + this x the burning blocks around it), so a big fire doesn't flatten into the light cap.
#define LIQUID_FIRE_BLOCK_SHARE 0.5
/// Light range of a block whose largest flames are big.
#define LIQUID_FIRE_BLOCK_RANGE_BIG 4
/// Light range of a block whose largest flames are medium.
#define LIQUID_FIRE_BLOCK_RANGE_MEDIUM 3
/// Light range of a block whose largest flames are small.
#define LIQUID_FIRE_BLOCK_RANGE_SMALL 3
/// Share of LIQUID_FIRE_BLOCK_POWER a block gives when its largest flames are big.
#define LIQUID_FIRE_BLOCK_POWER_BIG 1
/// Share of LIQUID_FIRE_BLOCK_POWER a block gives when its largest flames are medium.
#define LIQUID_FIRE_BLOCK_POWER_MEDIUM 0.7
/// Share of LIQUID_FIRE_BLOCK_POWER a block gives when its largest flames are small.
#define LIQUID_FIRE_BLOCK_POWER_SMALL 0.55

/* // @mod REMOVAL START
#define PARTIAL_TRANSFER_AMOUNT 0.3
*/ // @mod REMOVAL END
// @mod ADDITION START
/// Transfer limits use reagent units per second.
#define LIQUID_STEP_INTERVAL (1 SECONDS)
#define LIQUID_STEP_SECONDS (LIQUID_STEP_INTERVAL / (1 SECONDS))
/// At 79 microseconds per proposal in a flood with 5,000 fronts, eight proposals take about 0.64 ms.
#define LIQUID_FRONT_COST_MS 0.08
#define LIQUID_FRONT_BATCH 8
#define LIQUID_PIPE_GAIN 0.1
#define LIQUID_PIPE_DAMP 0.6
#define LIQUID_PIPE_MAX_SHARE 0.2
#define LIQUID_PIPE_CAP 100
#define LIQUID_BREACH_CAP 100
#define LIQUID_PRESSURE_MAX 30
#define ZTRAIT_LIQUID_OCEAN_LEVEL "Liquid Ocean Level"
#define LIQUID_SURGE_GAIN 0.5
#define LIQUID_OVERFILL_HEAD 2.5
#define LIQUID_FALL_SHARE 0.5
#define LIQUID_FALL_CAP 150
#define LIQUID_DRY_VOLUME 0.01
#define LIQUID_SETTLE_STEPS 4
/// Each outlet samples net flow for four steps. Only nearby rings wake.
#define LIQUID_FUNNEL_INTERVAL 4
#define LIQUID_FUNNEL_MAX_RINGS 32
#define LIQUID_FUNNEL_MAX_TILES 256
#define LIQUID_FUNNEL_HOLD_STEPS 4
/// A reservation can put a linked deck on the same physical z level.
#define IS_LIQUID_SIDE(a, b) ((a).z == (b).z && abs((a).x - (b).x) + abs((a).y - (b).y) == 1)
// @mod ADDITION END

/* // @mod REMOVAL START
#define LIQUID_MUTUAL_SHARE 1
#define LIQUID_NOT_MUTUAL_SHARE 2

#define LIQUID_GIVER 1
#define LIQUID_TAKER 2
*/ // @mod REMOVAL END
// @mod ADDITION START
/// Speed and direction thresholds prevent rapid changes in water effects.
#define LIQUID_FLOW_STILL 0
#define LIQUID_FLOW_SLOW 1
#define LIQUID_FLOW_FAST 2
#define LIQUID_FLOW_SLOW_ON 4
#define LIQUID_FLOW_SLOW_OFF 2.5
#define LIQUID_FLOW_FAST_ON 30
#define LIQUID_FLOW_FAST_OFF 20
#define LIQUID_FLOW_DIR_MARGIN 10
// @mod ADDITION END

//Required amount of a reagent to be simulated on turf exposures from liquids (to prevent gaming the system with cheap dillutions)
#define LIQUID_REAGENT_THRESHOLD_TURF_EXPOSURE 5

//Threshold at which the difference of height makes us need to climb/blocks movement/allows to fall down
#define TURF_HEIGHT_BLOCK_THRESHOLD 20

#define LIQUID_HEIGHT_DIVISOR 10
// @mod ADDITION START
/// One tint can cover several depths above this point on the pure water ramp.
#define LIQUID_WATER_MAX_STEP 580
/// Positive water volumes need single-unit shading in a thin film, then five-unit steps.
#define LIQUID_WATER_VOLUME_STEP(units) ((units) < LIQUID_ANKLES_LEVEL_HEIGHT * LIQUID_HEIGHT_DIVISOR ? max(1, round(units)) : round(min(units, LIQUID_WATER_MAX_STEP), 5))
/// At this depth or less, a puddle cannot spread or fill a container.
#define LIQUID_SPREAD_MIN_DEPTH 1
/// Wet tiles on a step form one pool when their surface levels differ by at most 0.25.
#define LIQUID_SETTLE_HEAD 0.25
// @mod ADDITION END

#define ONE_LIQUIDS_HEIGHT LIQUID_HEIGHT_DIVISOR
/* // @mod REMOVAL START

#define LIQUID_ATTRITION_TO_STOP_ACTIVITY 2
*/ // @mod REMOVAL END

//Perceived heat capacity for calculations with atmos sharing
#define REAGENT_HEAT_CAPACITY		5

#define LIQUID_STATE_PUDDLE			1
#define LIQUID_STATE_ANKLES			2
#define LIQUID_STATE_WAIST			3
#define LIQUID_STATE_SHOULDERS		4
#define LIQUID_STATE_FULLTILE		5
#define TOTAL_LIQUID_STATES			5
#define LYING_DOWN_SUBMERGEMENT_STATE_BONUS			2

#define LIQUID_STATE_FOR_HEAT_EXCHANGERS LIQUID_STATE_WAIST

#define LIQUID_ANKLES_LEVEL_HEIGHT 8
#define LIQUID_WAIST_LEVEL_HEIGHT 19
#define LIQUID_SHOULDERS_LEVEL_HEIGHT 29
#define LIQUID_FULLTILE_LEVEL_HEIGHT 39
// @mod ADDITION START

/// This map displaces the floor image below the transparent floor layer.
#define WATER_REFRACTION_PLANE -9
#define WATER_REFRACTION_RENDER_TARGET "*WATER_REFRACTION_RENDER_TARGET"
/// GLOB sends this signal when a plane offset gets its first water slice or loses its last slice.
#define COMSIG_WATER_REFRACTION(plane_offset) "water_refraction_[plane_offset]"
// @mod ADDITION END

// Puddle surfaces, set per reagent by liquid_surface. A pool draws the class holding the most volume; ties go to the lower define.
#define LIQUID_SURFACE_CLEAR 1
#define LIQUID_SURFACE_OPAQUE 2
#define LIQUID_SURFACE_BLOOD 3
#define LIQUID_SURFACE_OIL 4
#define LIQUID_SURFACE_FUEL 5
#define LIQUID_SURFACE_MIRROR 6
#define LIQUID_SURFACE_TAR 7
/// How many LIQUID_SURFACE_* classes there are.
#define LIQUID_SURFACE_COUNT 7
// @mod ADDITION START
/// Surfaces that show ripples, reflected lights and the distorted floor beneath them.
#define LIQUID_HAS_WAVES(surface) ((surface) == LIQUID_SURFACE_CLEAR || (surface) == LIQUID_SURFACE_BLOOD)
// @mod ADDITION END

// The pool's base art is one light grey, and each class's look was drawn over its own fill, so a pool's colour is its
// reagent mix times its class's factor.
/// Clear pools: a dark film, so a puddle darkens the floor instead of hazing it.
#define LIQUID_COLOR_FACTOR_CLEAR 0.322
/// Blood: a darker crimson under any blood colour.
#define LIQUID_COLOR_FACTOR_BLOOD 0.53
/// Opaque, oil, fuel, mirror and tar pools.
#define LIQUID_COLOR_FACTOR_OPAQUE 0.983

#define LIQUID_FIRE_STATE_NONE		0
#define LIQUID_FIRE_STATE_SMALL		1
#define LIQUID_FIRE_STATE_MILD		2
#define LIQUID_FIRE_STATE_MEDIUM	3
#define LIQUID_FIRE_STATE_HUGE		4
#define LIQUID_FIRE_STATE_INFERNO	5

/* // @mod REMOVAL START
//Threshold at which we "choke" on the water, instead of holding our breath
*/ // @mod REMOVAL END
// @mod ADDITION START
/// Rivers and hot springs supply a separate immersion effect.
#define LIQUID_IMMERSION_TRAIT "liquid_immersion"
/// A healthy mob gets one breath interval after its head goes under water.
#define LIQUID_BREATH_HOLD_TIME (8 SECONDS)

/// Above this oxygen damage threshold, a mob that cannot breathe under water also swallows liquid.
// @mod ADDITION END
#define OXYGEN_DAMAGE_CHOKING_THRESHOLD 15
/* // @mod REMOVAL START

#define IMMUTABLE_LIQUID_SHARE 1

#define LIQUID_RECURSIVE_LOOP_SAFETY 100 //Hundred loops at maximum for adjacency checking
*/ // @mod REMOVAL END

//Height at which we consider the tile "full" and dont drop liquids on it from the upper Z level
#define LIQUID_HEIGHT_CONSIDER_FULL_TILE 50

/* // @mod REMOVAL START
#define SSLIQUIDS_RUN_TYPE_TURFS 1
#define SSLIQUIDS_RUN_TYPE_GROUPS 2
#define SSLIQUIDS_RUN_TYPE_IMMUTABLES 3
#define SSLIQUIDS_RUN_TYPE_EVAPORATION 4
#define SSLIQUIDS_RUN_TYPE_FIRE 5
#define SSLIQUIDS_RUN_TYPE_FIRE_LIGHTS 6

#define LIQUID_GROUP_DECAY_TIME 3
*/ // @mod REMOVAL END
// @mod ADDITION START
#define SSLIQUIDS_RUN_TYPE_EDGES 1
#define SSLIQUIDS_RUN_TYPE_PROPOSE 2
#define SSLIQUIDS_RUN_TYPE_RESERVE 3
#define SSLIQUIDS_RUN_TYPE_COMMIT 4
#define SSLIQUIDS_RUN_TYPE_PUBLISH 5
#define SSLIQUIDS_RUN_TYPE_FUNNELS 6
#define SSLIQUIDS_RUN_TYPE_GROUPS 7
#define SSLIQUIDS_RUN_TYPE_POOL_JOBS 8
#define SSLIQUIDS_RUN_TYPE_WINDOWS 9
#define SSLIQUIDS_RUN_TYPE_CURRENTS 10
#define SSLIQUIDS_RUN_TYPE_ELECTRICITY 11
#define SSLIQUIDS_RUN_TYPE_EVAPORATION 12
#define SSLIQUIDS_RUN_TYPE_FIRE 13
#define SSLIQUIDS_RUN_TYPE_FIRE_LIGHTS 14
// @mod ADDITION END

//Scaled with how much a person is submerged
#define SUBMERGEMENT_REAGENTS_TOUCH_AMOUNT 60

#define CHOKE_REAGENTS_INGEST_ON_FALL_AMOUNT 4

#define CHOKE_REAGENTS_INGEST_ON_BREATH_AMOUNT 2

#define SUBMERGEMENT_PERCENT(carbon, liquids) min(1,(carbon.body_position == LYING_DOWN ? liquids.liquid_state+LYING_DOWN_SUBMERGEMENT_STATE_BONUS : liquids.liquid_state)/TOTAL_LIQUID_STATES)

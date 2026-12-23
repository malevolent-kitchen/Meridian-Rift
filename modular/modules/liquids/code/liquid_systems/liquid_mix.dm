/// Pools and shared mixtures track whole units separately from fractions. This preserves small
/// withdrawals after a large merge.
/datum/liquid_stock
	var/whole_volume = 0
	var/volume_carry = 0
	var/volume = 0

/datum/liquid_stock/proc/adjust_volume(delta, carry = 0)
	// Separate the integer part before the sum of the fractions, even for a large merge.
	var/integer = round(delta)
	whole_volume += integer
	if(delta != integer || carry)
		volume_carry += (delta - integer) + carry
		var/overflow = round(volume_carry)
		whole_volume += overflow
		volume_carry -= overflow
	if(whole_volume < 0)
		whole_volume = 0
		volume_carry = 0
	volume = whole_volume + volume_carry

/// A mixture holds its own stock until two independent holders touch. They then share fractions and
/// temperature. Each holder keeps its own volume.
/datum/liquid_mix
	parent_type = /datum/liquid_stock
	var/list/fractions = list()
	/// The read-only film contains fractions of the total volume. Recalculate it only when the
	/// composition changes.
	var/list/film
	var/temperature = T20C
	var/blood_color
	var/datum/liquid_reagent_look/look
	var/flammable_share = 0
	var/fire_power_per_unit = 0
	var/evaporating_share = 0
	/// Each front or pool maps to its local stock. A single holder needs no list.
	var/list/holders

/datum/liquid_mix/Destroy()
	SSliquids.cut_mixes -= src
	return ..()

/datum/liquid_mix/proc/track(datum/owner)
	if(!holders)
		holders = list()
		var/datum/liquid_stock/stock = new
		stock.adjust_volume(whole_volume, volume_carry)
		holders[owner] = stock

/datum/liquid_mix/proc/set_owner(datum/owner, datum/liquid_mix/replacement)
	if(istype(owner, /datum/liquid_group))
		var/datum/liquid_group/pool = owner
		pool.mix = replacement
		pool.mark_dirty()
	else
		var/obj/effect/abstract/liquid_turf/front = owner
		front.mix = replacement

/// Only the smaller set of holders changes references. More water between connected holders cannot blend
/// the same blood color or heat twice.
/datum/liquid_mix/proc/connect(datum/owner, datum/other_owner, datum/liquid_mix/other)
	RETURN_TYPE(/datum/liquid_mix)
	if(src == other)
		return src
	if(length(holders) < length(other.holders))
		return other.connect(other_owner, owner, src)
	track(owner)
	other.track(other_owner)
	for(var/datum/holder, stock in other.holders)
		holders[holder] = stock
		set_owner(holder, src)
	other.holders = null
	merge_from(other)
	return src

/// First inflow onto a dry floor. The total mixture stays the same.
/datum/liquid_mix/proc/extend(datum/owner, datum/receiving, amount)
	track(owner)
	var/datum/liquid_stock/source = holders[owner]
	var/datum/liquid_stock/shore = new
	source.adjust_volume(-amount)
	shore.adjust_volume(amount)
	holders[receiving] = shore

/// Move one share into a stable pool. Preserve all other holders.
/datum/liquid_mix/proc/fold(datum/from, datum/into)
	if(!holders)
		return
	var/datum/liquid_stock/stock = holders[from]
	var/datum/liquid_stock/destination = holders[into]
	if(destination)
		destination.adjust_volume(stock.whole_volume, stock.volume_carry)
	else
		holders[into] = stock
	holders -= from
	if(length(holders) == 1)
		holders = null

/// Local changes to the mixture cannot cross a cut. The next proposal reconnects open pairs even if their
/// surfaces match.
/datum/liquid_mix/proc/separate(datum/owner)
	var/datum/liquid_stock/stock = holders[owner]
	holders -= owner
	set_owner(owner, copy_for(stock.whole_volume, stock.volume_carry))
	if(length(holders) == 1)
		holders = null

/datum/liquid_mix/proc/queue_disconnect()
	if(holders)
		SSliquids.cut_mixes[src] = TRUE

/datum/liquid_mix/proc/get_amounts(units)
	var/list/amounts = list()
	if(units > 0)
		for(var/reagent_type, fraction in fractions)
			amounts[reagent_type] = fraction * units
	return amounts

/// Calculate fractions from a private list of positive quantities.
/datum/liquid_mix/proc/set_composition(list/amounts)
	PRIVATE_PROC(TRUE)
	// A color change can reach a connected pool without a volume transfer.
	for(var/datum/liquid_group/pool in holders)
		pool.mark_dirty()
	fractions = amounts
	film = null
	flammable_share = 0
	fire_power_per_unit = 0
	evaporating_share = 0
	if(!amounts[/datum/reagent/blood])
		blood_color = null
	if(!volume)
		look = null
		return
	var/over_water = length(amounts) > 1 && amounts[/datum/reagent/water]
	var/film_share = 0
	var/film_power = 0
	for(var/reagent_type, amount in amounts)
		var/datum/reagent/reagent_path = reagent_type
		var/fraction = amount / volume
		fractions[reagent_type] = fraction
		var/power = initial(reagent_path.liquid_fire_power)
		if(power)
			flammable_share += fraction
			fire_power_per_unit += fraction * power
			if(over_water)
				switch(initial(reagent_path.liquid_surface))
					if(LIQUID_SURFACE_OIL, LIQUID_SURFACE_FUEL, LIQUID_SURFACE_TAR)
						LAZYSET(film, reagent_type, fraction)
						film_share += fraction
						film_power += fraction * power
		if(initial(reagent_path.evaporates))
			evaporating_share += fraction

	if(length(fractions) == 1 && !blood_color)
		look = get_liquid_reagent_look(fractions[1])
	else
		look = new
		// Only the surface film supplies a fire. A bulk sample includes every reagent once.
		if(film)
			flammable_share = film_share
			fire_power_per_unit = film_power / film_share
			look.water_base = length(film) + 1 == length(fractions)
		var/list/surface = get_liquid_surface(film || fractions)
		look.surface_class = surface[1]
		look.surface_detail = surface[2]
		// Adding a trace of another reagent should not replace a whole pool's water tint.
		if(!film && look.surface_class == LIQUID_SURFACE_CLEAR && fractions[/datum/reagent/water] > 0.5)
			look.water_base = TRUE
		look.color = mix_liquid_color(fractions, blood_color)
		look.opacity = mix_opacity_from_reagent_list(fractions)
	if(isnull(look.scaled_color))
		look.scaled_color = scale_liquid_color(look.color, look.surface_class)

/// All units contribute to temperature. Only blood contributes to blood color.
/datum/liquid_mix/proc/blend_in(list/added, added_temp, added_blood_color, units = 0, datum/liquid_mix/donor)
	var/same_reagent = length(added) == 1 && look?.single_type == added[1]
	if(same_reagent)
		units = added[look.single_type]
	else if(!units)
		for(var/reagent_type, amount in added)
			units += amount
	if(units <= 0)
		return
	if(added_temp != temperature)
		temperature = (volume * temperature + units * added_temp) / (volume + units)
	var/list/amounts
	if(!same_reagent)
		amounts = get_amounts(volume)
	if(donor)
		adjust_volume(donor.whole_volume, donor.volume_carry)
	else
		adjust_volume(units)
	if(same_reagent)
		return
	var/blood = added[/datum/reagent/blood]
	if(blood > 0)
		var/list/by_color = list()
		by_color[added_blood_color || /datum/reagent/blood::color] = blood
		if(amounts[/datum/reagent/blood])
			by_color[blood_color || /datum/reagent/blood::color] += amounts[/datum/reagent/blood]
		blood_color = mix_colors_by_volume(by_color)
	for(var/reagent_type, amount in added)
		if(amount > 0)
			amounts[reagent_type] += amount
	set_composition(amounts)

/// Absorb a separate mixture. No member keeps a copy.
/datum/liquid_mix/proc/merge_from(datum/liquid_mix/other)
	blend_in(other.get_amounts(other.volume), other.temperature, other.blood_color, other.volume, other)
	qdel(other)

/datum/liquid_mix/proc/remove_volume(units)
	adjust_volume(-units)

/// Separate one holder. Keep the color and exact composition.
/datum/liquid_mix/proc/copy_for(units, carry = 0)
	RETURN_TYPE(/datum/liquid_mix)
	var/datum/liquid_mix/piece = new
	piece.adjust_volume(units, carry)
	piece.temperature = temperature
	piece.blood_color = blood_color
	piece.fractions = fractions.Copy()
	piece.film = film
	piece.look = look
	piece.flammable_share = flammable_share
	piece.fire_power_per_unit = fire_power_per_unit
	piece.evaporating_share = evaporating_share
	adjust_volume(-units, -carry)
	return piece

/// Fire and evaporation consume only the specified reagents.
/datum/liquid_mix/proc/remove_amounts(list/removed)
	var/list/remaining = list()
	var/consumed = 0
	for(var/reagent_type, fraction in fractions)
		var/amount = volume * fraction
		var/loss = min(amount, removed[reagent_type] || 0)
		consumed += loss
		if(amount > loss)
			remaining[reagent_type] = amount - loss
	if(length(remaining))
		remove_volume(consumed)
	else
		adjust_volume(-whole_volume, -volume_carry)
	set_composition(remaining)

/// Use the local share for the reaction with the spill. Keep the turf as the reaction site and preserve
/// its reagent holder.
/datum/liquid_mix/proc/react_at(turf/tile)
	var/datum/reagents/sample = new(max(10000, volume))
	sample.my_atom = tile
	sample.add_noreact_reagent_list(get_amounts(volume))
	sample.chem_temp = temperature
	if(sample.handle_reactions() || sample.is_reacting)
		var/list/products = list()
		var/units = 0
		for(var/datum/reagent/product as anything in sample.reagent_list)
			if(product.volume > 0)
				products[product.type] += product.volume
				units += product.volume
		temperature = sample.chem_temp
		adjust_volume(-whole_volume, -volume_carry)
		adjust_volume(units)
		set_composition(products)
	qdel(sample)

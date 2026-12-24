/// Six ice segments in a snowflake frame, one per layer of armor.
/atom/movable/screen/christmas_meter
	icon = 'modular_aphelion/modules/christmas_planet/icons/shell_meter.dmi'
	icon_state = "layers6"
	screen_loc = "CENTER:-96,TOP:-24"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = SCREENTIP_LAYER
	/// The screen list may outlive a transfer to a new body.
	var/client/viewer
	/// Only change the sprite when a layer breaks or the shell refills.
	var/displayed_layers = 6

/atom/movable/screen/christmas_meter/proc/show(mob/living/player)
	viewer = player.client
	if(viewer)
		viewer.screen += src

/atom/movable/screen/christmas_meter/Destroy(force)
	if(viewer)
		viewer.screen -= src
	viewer = null
	return ..()

/atom/movable/screen/christmas_meter/proc/refresh(obj/structure/christmas_snow_anomaly/storm)
	if(displayed_layers != storm.snow)
		displayed_layers = storm.snow
		icon_state = "layers[displayed_layers]"

/obj/structure/christmas_snow_anomaly
	/// The personal display for each connected rider in the clearing.
	var/list/atom/movable/screen/christmas_meter/meters = list()

/obj/structure/christmas_snow_anomaly/proc/refresh_displays()
	for(var/mob/living/player as anything in listeners)
		var/atom/movable/screen/christmas_meter/meter = meters[player]
		if(meter && meter.viewer != player.client)
			meters -= player
			QDEL_NULL(meter)
		if(!player.client)
			continue
		if(!meter)
			meter = new
			meter.show(player)
			meters[player] = meter
		meter.refresh(src)

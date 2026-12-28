/// The level our station map opens on, null when none of our cameras would show up on it
/obj/machinery/computer/security/proc/get_map_level()
	if(no_minimap)
		return null

	var/our_level = loc?.z
	var/list/viewable_networks = get_viewable_networks()
	for(var/obj/machinery/camera/camera as anything in SScameras.cameras)
		if(!SScameras.is_camera_available(camera, viewable_networks))
			continue
		var/turf/position = get_turf(camera)
		var/area/room = position?.loc
		// Same tiles that minimaps skip
		if(!room || room.skip_minimap_rendering || position.skip_minimap_rendering || isshuttleturf(position))
			continue
		if(position.z == our_level)
			return our_level
		. ||= position.z

/// unfortunate naming schema
/datum/turf_reservation/condo
	var/datum/map_template/condo/condo_template
	/// The lost & found kiosk spawned at this reservation's landing turf, for owned apartments only. Null for
	/// ordinary shared-room-number condos.
	var/obj/structure/apartment_mailbox/mailbox

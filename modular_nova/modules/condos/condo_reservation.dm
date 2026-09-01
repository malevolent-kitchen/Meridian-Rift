/// unfortunate naming schema
/datum/turf_reservation/condo
	var/datum/map_template/condo/condo_template
	/// Coordinate-owned structural policy for this loaded apartment generation.
	var/datum/apartment_layout_policy/apartment_layout
	/// Components protecting template-created perimeter instances for this loaded generation.
	var/list/apartment_shell_components
	/// Mutation/fingerprint scheduler for this exact loaded generation.
	var/datum/apartment_save_state/apartment_save_state
	/// Fail-closed lifecycle state after an unexpected partial physical replacement.
	var/quarantined = FALSE
	var/quarantine_reason
	/// The lost & found kiosk spawned at this reservation's landing turf, for owned apartments only. Null for
	/// ordinary shared-room-number condos.
	var/obj/structure/apartment_mailbox/mailbox

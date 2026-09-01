// CONDO_APARTMENTS: forces an immediate synchronous save instead of queue_save()'s next-tick timer, for
// SSapartments.Shutdown() during a clean reboot.
/datum/json_database/proc/save_now()
	cancel_queued_save()
	return save()

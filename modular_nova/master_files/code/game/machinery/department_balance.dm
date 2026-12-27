/obj/machinery/status_display/department_balance
	name = "department balance display"
	desc = "A digital screen displaying the current budget."

	current_mode = SD_MESSAGE
	text_color = COLOR_DISPLAY_GREEN
	header_text_color = COLOR_DISPLAY_YELLOW

	/// The account to display balance
	var/credits_account = ""
	/// The account to display balance
	var/default_logo = "default"

	/// The resolved bank account
	var/datum/bank_account/synced_bank_account = null
	/// If the screen is actively resetting or not
	var/display_reset_state = 0
	/// The text can stay the same while power, damage, color or display mode changes.
	var/needs_refresh = TRUE

/obj/machinery/status_display/department_balance/destwo
	name = "DS-2 Budget Monitor"
	credits_account = "DS2"
	default_logo = "synd"

/obj/machinery/status_display/department_balance/interdyne
	name = "Interdyne Budget Monitor"
	credits_account = "IP"

/obj/machinery/status_display/department_balance/tarkon
	name = "Tarkon Budget Monitor"
	credits_account = "TI"

/obj/machinery/status_display/department_balance/command
	name = "Command Budget Monitor"
	credits_account = "CMD"

/obj/machinery/status_display/department_balance/medical
	name = "Medical Budget Monitor"
	credits_account = "MED"

/obj/machinery/status_display/department_balance/security
	name = "Security Budget Monitor"
	credits_account = "SEC"

/obj/machinery/status_display/department_balance/science
	name = "Science Budget Monitor"
	credits_account = "SCI"

/obj/machinery/status_display/department_balance/cargo
	name = "Cargo Budget Monitor"
	credits_account = "CAR"

/obj/machinery/status_display/department_balance/engineering
	name = "Engineering Budget Monitor"
	credits_account = "ENG"

/obj/machinery/status_display/department_balance/civilian
	name = "Civilian Budget Monitor"
	credits_account = "CIV"

MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/destwo, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/interdyne, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/tarkon, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/command, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/medical, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/security, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/science, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/cargo, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/engineering, 32)
MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/status_display/department_balance/civilian, 32)

/obj/machinery/status_display/department_balance/post_machine_initialize()
	. = ..()
	start_process()
	display_reset_state = 0

/obj/machinery/status_display/department_balance/on_set_machine_stat(old_value)
	if((old_value ^ machine_stat) & (NOPOWER | BROKEN))
		needs_refresh = TRUE
	return ..()

/obj/machinery/status_display/department_balance/update_appearance(updates = ALL)
	. = ..()
	// A direct update_icon() can replace the overlays without updating the backlight.
	if(. & UPDATE_OVERLAYS)
		needs_refresh = FALSE

/// Update the active balance of the screens to be consistent with the department's budget
/obj/machinery/status_display/department_balance/proc/update_balance(seconds_per_tick)
	switch(SSticker.current_state)
		if(GAME_STATE_STARTUP, GAME_STATE_PREGAME, GAME_STATE_SETTING_UP)
			set_balance_message("CASH", "")
			return

	if(display_reset_state)
		if(display_reset_state < 10)
			display_reset_state += seconds_per_tick
			if(current_mode != SD_PICTURE || current_picture != default_logo || needs_refresh)
				current_mode = SD_PICTURE
				set_picture(default_logo)
			return
		display_reset_state = 0
		set_balance_message("CASH", " ", COLOR_DISPLAY_GREEN)
		return
	if(SPT_PROB(0.5, seconds_per_tick))
		display_reset_state = seconds_per_tick
		set_balance_message(" ", " ", COLOR_DISPLAY_GREEN)
		return

	if(isnull(synced_bank_account))
		synced_bank_account = SSeconomy.get_dep_account(credits_account == "" ? ACCOUNT_CAR : credits_account)
	var/balance = !synced_bank_account ? 0 : synced_bank_account.account_balance
	var/balance_remainder = round((balance % 1000) / 100)
	var/balance_color = text_color
	switch(balance)
		if(99999 to INFINITY)
			balance_color = COLOR_DISPLAY_GREEN
		if(74999 to 99999)
			balance_color = COLOR_SLIME_GOLD
		if(49999 to 74999)
			balance_color = COLOR_DISPLAY_YELLOW
		if(14999 to 49999)
			balance_color = COLOR_DISPLAY_ORANGE
		if(-INFINITY to 14999)
			balance_color = COLOR_DISPLAY_RED
#define BALANCE_THRESHOLD_1M 1000000
#define BALANCE_THRESHOLD_1K 1000
	// Show one decimal place for abbreviated balances, e.g. 50,251 credits becomes 50.2K.
	var/amount
	if(balance > 999999)
		balance_remainder = round((balance % BALANCE_THRESHOLD_1M) / 100000)
		amount = "[round(balance / BALANCE_THRESHOLD_1M)].[balance_remainder]M"
	else if(balance > 99999 || balance > BALANCE_THRESHOLD_1K && balance_remainder == 0)
		amount = "[round(balance / BALANCE_THRESHOLD_1K)]K"
	else if(balance > BALANCE_THRESHOLD_1K)
		amount = "[round(balance / BALANCE_THRESHOLD_1K)].[balance_remainder]K"
	else
		amount = "[balance]"
	set_balance_message("CASH", amount, balance_color)
#undef BALANCE_THRESHOLD_1M
#undef BALANCE_THRESHOLD_1K

/// The shared setter already refreshes changed text. Color thresholds can fall within one displayed amount.
/obj/machinery/status_display/department_balance/proc/set_balance_message(header, amount, balance_color = text_color)
	if(current_mode != SD_MESSAGE || text_color != balance_color)
		needs_refresh = TRUE
	current_mode = SD_MESSAGE
	text_color = balance_color
	set_messages(header, amount)
	if(needs_refresh)
		update_appearance(UPDATE_OVERLAYS)

/obj/machinery/status_display/department_balance/process(seconds_per_tick)
	update_balance(seconds_per_tick)

/obj/machinery/status_display/department_balance/receive_signal(datum/signal/signal)
	return

/obj/machinery/status_display/department_balance/Destroy()
	stop_process()
	return ..()

/**
 * Adds the display to the SSdigital_clock process list
 */
/obj/machinery/status_display/department_balance/proc/start_process()
	START_PROCESSING(SSdigital_clock, src)

/**
 * Removes the display to the SSdigital_clock process list
 */
/obj/machinery/status_display/department_balance/proc/stop_process()
	STOP_PROCESSING(SSdigital_clock, src)

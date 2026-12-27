/datum/unit_test/department_balance
	/// Count actual overlay rebuilds, including those from the shared message setter.
	var/refreshes = 0

/datum/unit_test/department_balance/proc/on_refresh()
	SIGNAL_HANDLER
	refreshes++

/datum/unit_test/department_balance/Run()
	var/obj/machinery/status_display/department_balance/display = allocate(/obj/machinery/status_display/department_balance)
	var/datum/bank_account/account = allocate(/datum/bank_account, "Budget", null, 1, FALSE)
	display.synced_bank_account = account
	display.set_machine_stat(NONE)
	display.display_reset_state = 0
	// Zero elapsed time keeps the random reset from interrupting the test.
	account.account_balance = 14997
	display.update_balance(0)
	TEST_ASSERT_EQUAL(display.message2, "14.9K", "Balances below the threshold should use one decimal place.")
	TEST_ASSERT_EQUAL(display.text_color, COLOR_DISPLAY_RED, "The balance should start in red.")
	RegisterSignal(display, COMSIG_ATOM_UPDATE_OVERLAYS, PROC_REF(on_refresh))

	display.update_balance(0)
	account.account_balance = 14998
	display.update_balance(0)
	TEST_ASSERT_EQUAL(refreshes, 0, "An unchanged or rounded balance rebuilt the display.")

	account.account_balance = 14999
	display.update_balance(0)
	TEST_ASSERT_EQUAL(refreshes, 1, "The color threshold should refresh the same amount once.")
	TEST_ASSERT_EQUAL(display.message2, "14.9K", "The threshold should keep the same text.")
	var/obj/effect/overlay/status_display_text/amount = get_status_text(display.message_key_2)
	TEST_ASSERT(findtext(amount?.maptext, COLOR_DISPLAY_ORANGE), "The displayed balance kept the old color.")

	refreshes = 0
	account.account_balance = 15000
	display.update_balance(0)
	TEST_ASSERT_EQUAL(display.message2, "15K", "Whole thousands should omit the decimal.")
	TEST_ASSERT_EQUAL(refreshes, 1, "New text should only refresh once.")

	display.emp_act(EMP_HEAVY)
	TEST_ASSERT_NULL(display.message_key_2, "The EMP picture should hide the balance.")
	display.update_balance(0)
	TEST_ASSERT_NOTNULL(display.message_key_2, "The same amount should reappear after an EMP.")

	display.emp_act(EMP_HEAVY)
	display.set_machine_stat(NOPOWER)
	display.update_balance(0)
	TEST_ASSERT_EQUAL(display.light_range, 0, "The EMP picture stayed lit without power.")
	TEST_ASSERT_NULL(display.message_key_2, "The balance stayed visible without power.")
	display.set_machine_stat(NONE)
	display.update_balance(0)
	TEST_ASSERT_NOTNULL(display.message_key_2, "The same amount should reappear when powered.")

	// A partial redraw can clear the text between two polls, even if power is back by the next one.
	display.set_machine_stat(NOPOWER)
	display.update_icon(UPDATE_OVERLAYS)
	display.set_machine_stat(NONE)
	display.update_balance(0)
	TEST_ASSERT_NOTNULL(display.message_key_2, "Restoring power between polls left the screen blank.")

	display.display_reset_state = 1
	display.update_balance(1)
	TEST_ASSERT_EQUAL(display.current_mode, SD_PICTURE, "The reset should show the logo.")
	TEST_ASSERT_EQUAL(display.current_picture, display.default_logo, "The reset should replace the EMP picture.")
	TEST_ASSERT_NULL(display.message_key_2, "The reset logo should hide the balance.")
	refreshes = 0
	display.update_balance(1)
	TEST_ASSERT_EQUAL(refreshes, 0, "The reset logo was redrawn while it was already visible.")
	display.set_machine_stat(NOPOWER)
	display.update_icon(UPDATE_OVERLAYS)
	display.update_balance(1)
	TEST_ASSERT_EQUAL(display.light_range, 0, "The reset logo stayed lit without power.")
	display.set_machine_stat(NONE)
	display.update_balance(1)
	TEST_ASSERT(display.light_range > 0, "The reset logo did not light up when power returned.")
	display.display_reset_state = 10
	display.update_balance(0)
	TEST_ASSERT_EQUAL(display.message2, " ", "The reset should clear the old amount.")
	display.update_balance(0)
	TEST_ASSERT_EQUAL(display.message2, "15K", "The amount should return after the reset.")
	TEST_ASSERT_NOTNULL(display.message_key_2, "The balance should reappear after a reset.")

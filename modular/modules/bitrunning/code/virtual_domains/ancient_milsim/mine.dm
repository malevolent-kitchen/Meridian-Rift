/obj/item/mine/explosive/light/ancient_milsim
	name = "low-yield stealth landmine"
	desc = "When activated, arms itself into a low-yield low-visibility explosive landmine, perfect for setting traps in tight corridors."
	light_range = 1
	light_power = 0.5
	light_color = COLOR_VIVID_RED
	light_on = FALSE
	arm_on_mapload = FALSE
	arm_time = 4.5 SECONDS // same as the old spawner, 3 to deploy and 1.5 to arm

/obj/item/mine/explosive/light/ancient_milsim/set_armed(new_armed)
	alpha = new_armed ? 155 : initial(alpha)
	. = ..()
	set_light(l_on = new_armed)

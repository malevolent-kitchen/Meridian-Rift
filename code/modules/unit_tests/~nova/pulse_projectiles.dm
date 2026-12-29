/// Pulse rifles and admin weapons share the same impact handler.
/datum/unit_test/pulse_projectiles/Run()
	var/obj/structure/chair/target = allocate(__IMPLIED_TYPE__)
	for(var/beam_type in list(/obj/projectile/beam/laser/pulse, /obj/projectile/beam/laser/pulse/shotgun, /obj/projectile/beam/laser/pulse/heavy))
		var/obj/projectile/beam/laser/pulse/beam = allocate(beam_type)
		var/hit = beam.on_hit(target, 0, FALSE)
		// Remove only this test's chair before the explosion subsystem can process it.
		var/queued = 0
		for(var/atom/movable/pending as anything in SSexplosions.med_mov_atom)
			if(pending == target)
				queued++
		SSexplosions.med_mov_atom.RemoveAll(target)
		TEST_ASSERT_EQUAL(hit, BULLET_ACT_HIT, "[beam_type] lost the normal hit result.")
		TEST_ASSERT_EQUAL(queued, 1, "[beam_type] should queue one heavy reaction per impact.")

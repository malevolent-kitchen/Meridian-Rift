/////// Roundstart Techweb/////////

/datum/techweb_node
	/// Whether this node starts unlocked if the enable_nova_techweb_starting_nodes config is ENABLED
	var/nova_starting_node = TRUE

/datum/techweb_node/New()
	if(nova_starting_node && CONFIG_GET(flag/enable_nova_techweb_starting_nodes))
		node_flags |= TECHWEB_NODE_STARTER
	return ..()

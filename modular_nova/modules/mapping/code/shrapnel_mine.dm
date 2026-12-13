/obj/item/mine/shrapnel/human_only
	name = "sophisticated shrapnel mine"
	desc = "A deadly mine, this one seems to be modified to trigger for humans only?"

/obj/item/mine/shrapnel/human_only/can_trigger(atom/movable/on_who)
	return ishuman(on_who) && ..()

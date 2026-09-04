/datum/raw_del_policy_fixture/proc/safe()
	var/value = IDENTITY(1)

/// This deliberately long documentation gap is unrelated to the macro above.
/// It represents ordinary masked comments in a production source file.
/// The context finder may look across whitespace for continuation syntax,
/// but should not charge that whitespace before learning whether it continues.
/// Keeping the gap above the context-line limit reproduces the full-tree bug.
/// None of these lines contributes executable syntax after lexical masking.
/// The next declaration starts a distinct statement at a lower indentation.
/// Therefore the earlier complete macro expression must remain independently safe.

/datum/raw_del_policy_fixture/other
	var/list/values = IDENTITY(list(
		1,
		2,
		3,
		4,
		5,
		6,
		7,
		8,
	))

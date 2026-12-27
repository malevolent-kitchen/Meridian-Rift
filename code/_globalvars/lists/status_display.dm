// All valid inputs to status display post_status
GLOBAL_LIST_INIT(status_display_approved_pictures, list(
	"blank",
	"shuttle",
	"default",
	"biohazard",
	"lockdown",
	"greenalert",
	"bluealert",
	// @mod ADD START - Alert Levels
	"violetalert",
	"orangealert",
	"amberalert",
	// @mod ADD END
	"redalert",
	"deltaalert",
	// @mod ADD START - Alert Levels
	"gammaalert",
	"epsilonalert",
	"federalalert",
	// @mod ADD END
	"redalert",
	"deltaalert",
	"radiation",
	"currentalert", //For automatic set of status display on current level
))

// Members of status_display_approved_pictures that are actually states and not alert values
GLOBAL_LIST_INIT(status_display_state_pictures, list(
	"blank",
	"shuttle",
))

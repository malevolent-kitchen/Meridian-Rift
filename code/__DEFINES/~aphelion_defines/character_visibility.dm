// What a player can hide on characters, one bit each (/datum/preferences/proc/hidden_character_parts()).
/// Penises. The bulges they make in clothing stay.
#define HIDE_DRAWN_PENIS (1<<0)
/// Testicles.
#define HIDE_DRAWN_TESTICLES (1<<1)
/// Clothing bulges, and what only shows because of them. A penis in the open stays.
#define HIDE_DRAWN_BULGES (1<<2)
/// Vaginas.
#define HIDE_DRAWN_VAGINA (1<<3)
/// Breasts.
#define HIDE_DRAWN_BREASTS (1<<4)
/// Butts.
#define HIDE_DRAWN_BUTT (1<<5)
/// Anuses.
#define HIDE_DRAWN_ANUS (1<<6)
/// Climax residue on skin and clothing. Other dirt stays.
#define HIDE_DRAWN_CLIMAX (1<<7)
/// Everything above.
#define HIDE_DRAWN_ALL ((1<<8)-1)
/// Hiding either one makes clothing cut for a bulge whole again.
#define HIDES_CUTS (HIDE_DRAWN_PENIS|HIDE_DRAWN_BULGES)

// Names for the overlays a player can hide (SScharacter_visibility.part_names). An overlay keeps its name in every copy,
// so whatever groups, splits or moves overlays needn't know about them.
/// A penis or its sheath, or a device worn over it.
#define DRAWN_PENIS_NAME "drawn penis"
/// Testicles in the open.
#define DRAWN_TESTICLES_NAME "drawn testicles"
/// A vagina.
#define DRAWN_VAGINA_NAME "drawn vagina"
/// Breasts.
#define DRAWN_BREASTS_NAME "drawn breasts"
/// A butt.
#define DRAWN_BUTT_NAME "drawn butt"
/// An anus.
#define DRAWN_ANUS_NAME "drawn anus"

/// The cell a coordinate falls in. A 21-tile view can peer 8 more tiles, and 6 are left for big sprites and gliding.
#define CHARACTER_CELL(coord) ROUND_UP((coord) / 24)
/// The deck of a viewer with a second map open, which can show any place.
#define CHARACTER_DECK_ANY -1
/// The deck of a screen object, which is on no map.
#define CHARACTER_DECK_NONE 0

/// From /atom/proc/RecalculateInvisibility(), before the value changes: ()
#define COMSIG_ATOM_RECALCULATE_INVISIBILITY "atom_recalculate_invisibility"

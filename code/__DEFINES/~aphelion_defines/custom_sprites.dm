/// Most colors one drawing's palette may hold.
#define CUSTOM_SPRITE_MAX_COLORS 63
/// Most colors in an account's Custom palette.
#define CUSTOM_SPRITE_MAX_CUSTOM_COLORS 16
/// Palette index characters. The first one is transparent, so palette index N is character N + 1.
#define CUSTOM_SPRITE_INDEX_ALPHABET "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-_"
/// Width of wide drawings, which extend equally past both sides of the body's 32-pixel canvas.
#define CUSTOM_SPRITE_TAUR_WIDTH 64
/// Height of tall drawings (hair, ears, horns and head accessories), which reach past the top of the body's 32-pixel canvas.
#define CUSTOM_SPRITE_TALL_HEIGHT 48
/// The bald base hairstyle whose custom hair canvas is CUSTOM_SPRITE_TALL_HEIGHT tall.
#define CUSTOM_SPRITE_TALL_HAIRSTYLE "Bald (Tall Canvas)"
/// Marking zone for the taur lower body.
#define CUSTOM_MARKING_ZONE_TAUR "taur"
/// Marking zone for a fully erect penis. The soft one's is its organ slot, as every other body part's is.
#define CUSTOM_MARKING_ZONE_PENIS_ERECT "penis_erect"
/// Exposure flag of a whole-body canvas: the body's parts are hidden, so paint goes on what's behind them.
#define CUSTOM_SPRITE_PARTS_HIDDEN (1<<0)
/// Exposure flag of a whole-body canvas: its underwear is hidden.
#define CUSTOM_SPRITE_UNDERWEAR_HIDDEN (1<<1)
/// Exposure flag of a whole-body canvas: the penis is drawn erect.
#define CUSTOM_SPRITE_ERECT (1<<2)
/// Size limit of an account's drawing sidecar.
#define CUSTOM_SPRITE_MAX_SIDECAR_BYTES (16 * 1024 * 1024)
/// Size limit of an imported style file: tall hair with three appendages of incompressible art fits.
#define CUSTOM_STYLE_MAX_BYTES 32768
/// Most appendage layers custom hair carries, each like one of a hairstyle's hair_appendages_inner or _outer pieces.
#define CUSTOM_SPRITE_MAX_APPENDAGES 3
/// Longest appendage name, in characters.
#define CUSTOM_SPRITE_MAX_APPENDAGE_NAME 20
/// Size limit of an imported whole-body style file, which carries up to one drawing per region.
#define CUSTOM_STYLE_MAX_BODY_BYTES 163840
/// Most steps whose points one view of the window's canvas keeps for its next encode: past them, or past as many points
/// as the view has pixels, the view is encoded whole instead, so a view the window doesn't show holds no more.
#define CUSTOM_SPRITE_MAX_PATCH_STEPS 16

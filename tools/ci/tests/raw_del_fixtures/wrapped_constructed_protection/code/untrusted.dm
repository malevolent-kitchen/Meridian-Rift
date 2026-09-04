#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)
#define IDENTITY(value) value

IDENTITY(CAT(GENERAL_PROTECT_, DATUM))(/atom)

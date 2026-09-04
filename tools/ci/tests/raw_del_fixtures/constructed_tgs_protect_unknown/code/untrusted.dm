#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)

CAT(TGS_PROTECT_, DATUM)(/datum/unreviewed)

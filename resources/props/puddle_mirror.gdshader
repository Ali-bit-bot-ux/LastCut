shader_type spatial;
// Puddle for the high preset: also mirrors the lamps and walls around it.
render_mode depth_draw_never, shadows_disabled, specular_schlick_ggx;

#define PUDDLE_MIRROR
#include "res://resources/props/puddle_body.gdshaderinc"

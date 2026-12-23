shader_type spatial;
// Still or rained-on water. The mesh fades towards the shore through the vertex alpha.
render_mode depth_draw_never, shadows_disabled, specular_schlick_ggx;

#include "res://resources/props/puddle_body.gdshaderinc"

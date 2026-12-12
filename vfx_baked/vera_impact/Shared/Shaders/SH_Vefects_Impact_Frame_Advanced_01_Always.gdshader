// Vefects - SH_Vefects_Impact_Frame_Advanced_01_Always: alpha blended, back faces culled, drawn on top of everything (no depth test).
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_draw_never, depth_test_disabled, blend_mix, cull_back;

#include "res://vfx_baked/vera_impact/Shared/Shaders/SH_Vefects_Impact_Frame_Advanced_01_Always.gdshaderinc"

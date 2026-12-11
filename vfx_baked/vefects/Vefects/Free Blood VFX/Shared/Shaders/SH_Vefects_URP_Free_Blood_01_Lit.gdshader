// Vefects - SH_Vefects_URP_Free_Blood_01_Lit: alpha blended, back faces culled.
shader_type spatial;
render_mode skip_vertex_transform, depth_draw_never, blend_mix, cull_back;

#define VFX_LIT
#include "res://vfx_baked/vefects/Vefects/Free Blood VFX/Shared/Shaders/SH_Vefects_URP_Free_Blood_01_Lit.gdshaderinc"

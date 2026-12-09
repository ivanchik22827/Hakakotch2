shader_type spatial;
render_mode unshaded;
#include "../space_fx_math.gdshaderinc"

void fragment() {
	float grazing = pow(1.0-max(0.0,dot(normalize(NORMAL),normalize(VIEW))),4.8);
	ALBEDO = vec3(0.005,0.003,0.009) + tint.rgb*grazing*(0.92+0.08*sin(phase*30.0));
}

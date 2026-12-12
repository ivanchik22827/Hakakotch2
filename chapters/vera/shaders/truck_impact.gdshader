shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear;
uniform float phase = 0.0;
void fragment(){
	float k = 1.0 - smoothstep(0.35,1.0,phase);
	vec2 d = SCREEN_UV - 0.5;
	float row = floor(SCREEN_UV.y*320.0);
	float jitter = fract(sin(row*46.73+floor(phase*13.0))*4365.5)-0.5;
	vec2 uv = SCREEN_UV + d * (0.035*sin(length(d)*38.0-phase*18.0)+0.035*jitter)*k;
	vec3 raw = textureLod(frame,uv,0.0).rgb;
	float luma = dot(raw,vec3(0.299,0.587,0.114));
	float ink = smoothstep(0.32,0.43,luma+0.055*jitter);
	float negative = 1.0-smoothstep(0.18,0.25,phase);
	vec3 grade = mix(vec3(0.026,0.04,0.085),vec3(0.92,0.94,1.0),mix(ink,1.0-ink,negative));
	COLOR = vec4(mix(raw,grade,k),1.0);
}

// tags: 2d, dissolve, transition, animated
shader_type canvas_item;
uniform vec4 edge_color : source_color = vec4(0.2, 0.9, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float edge_width : hint_range(0.0, 0.2) = 0.035;
void fragment() {
	float noise = fract(sin(dot(floor(UV * 32.0), vec2(12.9898, 78.233))) * 43758.5453);
	float mask = smoothstep(progress - 0.04, progress + 0.04, UV.x + (noise - 0.5) * 0.22);
	float edge = 1.0 - smoothstep(edge_width, edge_width * 2.0, abs(UV.x - progress));
	COLOR = vec4(mix(vec3(0.0), edge_color.rgb, edge), mask);
}

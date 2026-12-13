shader_type canvas_item;
render_mode unshaded;

// The menu engraving is printed on black paper. Use its ink density as coverage
// so the red medallion doesn't add to white plumage and clip the woodcut detail.
void fragment() {
	vec3 ivory = texture(TEXTURE, UV).rgb;
	float paper = smoothstep(0.01, 0.125, ivory.r);
	COLOR = vec4(ivory * vec3(1.0, 0.99, 0.94), paper * COLOR.a);
}

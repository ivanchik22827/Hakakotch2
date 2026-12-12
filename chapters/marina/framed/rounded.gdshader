shader_type canvas_item;
// Скруглённая картинка. rim затемняет её у самого края: экран сидит в корпусе, а не лежит сверху.

uniform vec2 box = vec2(100.0);   // размер узла, его же пиксели
uniform float radius = 20.0;
uniform float rim : hint_range(0.0, 1.0) = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 half_box = box * 0.5;
	vec2 q = abs(at - half_box) - half_box + radius;
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float shade = exp(edge / max(radius * 0.35, 1.0));
	COLOR.rgb *= 1.0 - rim * clamp(shade, 0.0, 1.0);
	COLOR.a *= 1.0 - smoothstep(-1.0, 0.5, edge);
}

// Vefects - SH_Vefects_Impact_Frame_Advanced_01_Always (Unity URP Unlit, Amplify Shader Editor), Forward pass.
// Impact frame: a huge camera facing particle drawn on top of everything (no depth test) that turns the opaque scene
// behind it (URP Opaque Texture = Godot screen texture, both captured after the opaque pass) into a high contrast,
// optionally inverted / desaturated frame:
//  1. The scene is sampled with a small radial distortion (a noise panned in polar coordinates around the particle
//     centre, fading out towards the particle edge).
//  2. It is boosted and pushed through a contrast curve (per particle contrast / boost), clamped, then optionally
//     inverted and desaturated.
//  3. Its luminance is eroded into a black / white mask, or used to look up a color LUT.
//  4. A radial "core" LUT mask (speed lines: the LUT core texture sampled along the radius, distorted by a second
//     polar noise) paints the core colors (black, or white when the frame is inverted) over the result.
// The particle's own color tints it, and a radial mask (radius / hardness / erosion) fades the quad's corners.
// The noise and LUT core samples use the derivatives of the plain particle UV (not of the polar coordinates) to
// pick the mip level, so the seam of the angle coordinate does not show.
// The URP asset of the pack (PC) downsamples the Opaque Texture 2x (bilinear): impact_scene_color() reproduces it.
// Vertex streams (renderer: UV, Custom1.xyzw, Custom2.xyzw):
//   TEXCOORD0.xy = UV, TEXCOORD0.z = radial distortion intensity (Custom1.x), TEXCOORD0.w = desaturation (Custom1.y),
//   TEXCOORD1.x = contrast (Custom1.z), TEXCOORD1.y = invert (Custom1.w), TEXCOORD1.z = boost (Custom2.x),
//   TEXCOORD1.w = noise size (Custom2.y), TEXCOORD2.x = LUT core pan (Custom2.z).
// Vertex color: tint (rgb) and opacity (a).
// Render state (blend / cull / no depth test) is set by the variant .gdshader files that include this one.

group_uniforms Contrast;
/** Luminance threshold of the black / white erosion of the contrasted scene. */
uniform float contrast_erosion = 0.0;
uniform float contrast_erosion_smoothness = 0.1;
group_uniforms;

group_uniforms LUT_Color;
uniform sampler2D lut_color : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 lut_color_sampling = ivec3(0, 0, 1);
/** LUT coordinate = eroded luminance * amplitude + offset (same coordinate on U and V), panned by the speed. */
uniform float lut_color_amplitude = 1.0;
/** Blend between the black / white erosion (0) and the LUT color (1). */
uniform float lut_color_lerp = 0.0;
uniform float lut_color_offset = 0.0;
uniform float lut_color_speed = 0.0;
group_uniforms;

group_uniforms LUT_Core;
uniform sampler2D lut_core_mask : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 lut_core_mask_sampling = ivec3(0, 0, 1);
/** LUT core coordinate = (1 - radius * amplitude) + offset. */
uniform float lut_core_amplitude = 2.0;
/** 1: the core color follows the invert stream (lut_core_color_inverted on inverted frames). */
uniform float lut_core_can_invert = 1.0;
uniform vec4 lut_core_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 lut_core_color_inverted : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float lut_core_distort_amount = 0.2;
/** Blend of the core over the frame color (before the particle tint). */
uniform float lut_core_lerp = 0.0;
/** UV scale (xy) of the core noise in polar coordinates (x is multiplied by the noise size stream). */
uniform vec4 lut_core_noise_size = vec4(1.0, 0.01, 0.0, 0.0);
/** UV pan speed (xy) of the core noise. */
uniform vec4 lut_core_noise_speed = vec4(3.333, 10.0, 0.0, 0.0);
uniform float lut_core_offset = 0.0;
/** Blend of the core over the tinted frame (after the particle tint). */
uniform float lut_core_over_particle_color_lerp = 0.0;
/** Angle steps of the quantized polar coordinates of the core noise. */
uniform float lut_core_quantize_uv_radius = 2048.0;
uniform float lut_core_speed = 0.0;
group_uniforms;

group_uniforms Mask;
uniform float mask_radius = 0.0;
uniform float mask_hardness = 1.0;
uniform float mask_erosion = 0.0;
uniform float mask_erosion_smoothness = 0.1;
group_uniforms;

group_uniforms Radial;
uniform sampler2D noise_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 noise_texture_sampling = ivec3(0, 0, 1);
/** Scene color multiplier (times the boost stream) before the contrast. */
uniform float boost = 1.0;
/** Angle steps of the quantized polar coordinates of the distortion noise. */
uniform float quantize_uv_radius = 2048.0;
/** Blend between the smooth (0) and the quantized (1) polar coordinates of both noises. */
uniform float quantized_radius_lerp = 0.0;
uniform float radial_distortion_amount = 0.05;
/** Blend between the radial distortion (0) and the distortion through the graph's cheap contrast node (1). */
uniform float radial_distortion_cheap_contrast_lerp = 1.0;
uniform float radial_mask = 0.0;
uniform float radial_mask_strength = 1.0;
/** UV scale (xy) of the distortion noise in polar coordinates (x is multiplied by the noise size stream). */
uniform vec4 size_value = vec4(10.0, 0.01, 0.0, 0.0);
/** UV pan speed (xy) of the distortion noise. */
uniform vec4 speed = vec4(3.333, 10.0, 0.0, 0.0);
group_uniforms;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
/** URP Opaque Downsampling of the original project: 1 = none, 2 = 2x bilinear. */
const int OPAQUE_DOWNSAMPLING = 2;
const vec3 LUMINANCE = vec3(0.299, 0.587, 0.114);

/** The scene behind the effect at a Godot screen UV, like URP's Opaque Texture: with 2x downsampling every half
 *  resolution texel is the mean of a 2x2 block of the screen, then sampled bilinearly. */
vec3 impact_scene_color(vec2 uv) {
	if (OPAQUE_DOWNSAMPLING <= 1) {
		return textureLod(screen_texture, uv, 0.0).rgb;
	}
	vec2 full = vec2(textureSize(screen_texture, 0));
	vec2 half_size = max(floor(full * 0.5), vec2(1.0));
	vec2 p = clamp(uv, 0.0, 1.0) * half_size - 0.5;
	vec2 i0 = floor(p);
	vec2 fr = p - i0;
	vec2 i1 = min(i0 + 1.0, half_size - 1.0);
	i0 = max(i0, vec2(0.0));
	// Half resolution texel (i, j) = bilinear fetch at the centre of its 2x2 full resolution block.
	vec3 c00 = textureLod(screen_texture, (2.0 * vec2(i0.x, i0.y) + 1.0) / full, 0.0).rgb;
	vec3 c10 = textureLod(screen_texture, (2.0 * vec2(i1.x, i0.y) + 1.0) / full, 0.0).rgb;
	vec3 c01 = textureLod(screen_texture, (2.0 * vec2(i0.x, i1.y) + 1.0) / full, 0.0).rgb;
	vec3 c11 = textureLod(screen_texture, (2.0 * vec2(i1.x, i1.y) + 1.0) / full, 0.0).rgb;
	return mix(mix(c00, c10, fr.x), mix(c01, c11, fr.x), fr.y);
}

/** Amplify "Contrast" node: per channel c * x + 0.5 * (1 - c) * w, alpha unchanged. */
vec4 cheap_contrast(float c, vec4 color) {
	float t = 0.5 * (1.0 - c);
	return vec4(color.rgb * c + t * color.a, color.a);
}

/** Polar coordinates of a 0..1 UV around its centre: x = angle (0..1), y = radius (1 at the edge midpoints). */
vec2 polar_coords(vec2 uv) {
	vec2 centered = uv * 2.0 - 1.0;
	return vec2(fract(atan(centered.x, centered.y) / TAU), length(centered));
}

/** Polar coordinates with the angle quantized to `steps` steps, blended in by quantized_radius_lerp. */
vec2 quantized_polar(vec2 polar, float steps) {
	vec2 quantized = vec2(floor(polar.x * steps) / steps, polar.y);
	return mix(polar, quantized, quantized_radius_lerp);
}

#include "res://vfx_baked/vera_impact/Shared/Shaders/VFX_Unity_Common.gdshaderinc"

/** vfx_sample() with explicit derivatives (HLSL tex2D(s, uv, ddx, ddy)); dx / dy are derivatives of a Unity UV. */
vec4 impact_sample_grad(sampler2D tex, vec2 uv_unity, vec2 dx, vec2 dy, ivec3 s) {
	vec2 uv = uv_unity;
	if (s.x != 0 || s.y != 0) {
		vec2 h = 0.5 / vec2(textureSize(tex, 0));
		if (s.x != 0) {
			uv.x = clamp(uv.x, h.x, 1.0 - h.x);
		}
		if (s.y != 0) {
			uv.y = clamp(uv.y, h.y, 1.0 - h.y);
		}
	}
	vec4 c = textureGrad(tex, vec2(uv.x, 1.0 - uv.y), vec2(dx.x, -dx.y), vec2(dy.x, -dy.y));
	if (s.z != 0) {
		c.rgb = vfx_srgb_to_linear(c.rgb);
	}
	return c;
}

void fragment() {
	vec2 uv = vfx_tc0.xy;
	float intensity = vfx_tc0.z;
	float desaturation = vfx_tc0.w;
	float contrast = vfx_tc1.x;
	float invert = vfx_tc1.y;
	float boost_stream = vfx_tc1.z;
	float noise_size = vfx_tc1.w;
	float lut_core_pan = vfx_tc2.x;

	vec2 uv_dx = dFdx(uv);
	vec2 uv_dy = dFdy(uv);
	vec2 polar = polar_coords(uv);
	// 1 at the particle centre, 0 at its edge (and beyond).
	float radial_falloff = clamp(1.0 - clamp(length(uv * 2.0 - 1.0), 0.0, 1.0), 0.0, 1.0);

	// Radial distortion of the scene.
	vec2 noise_uv = TIME * speed.xy + quantized_polar(polar, quantize_uv_radius) * vec2(size_value.x * noise_size, size_value.y);
	vec2 noise = impact_sample_grad(noise_texture, noise_uv, uv_dx, uv_dy, noise_texture_sampling).rg;
	vec4 distortion = vec4((noise - 0.5) * 2.0 * radial_falloff * (radial_distortion_amount * intensity), 0.0, 0.0);
	// The graph's cheap contrast node gets a zero color here, so this branch fades the distortion out.
	float radial_contrast = clamp(clamp(radial_falloff * radial_mask_strength, 0.0, 1.0) - radial_mask, 0.0, 1.0);
	distortion = mix(distortion, distortion * cheap_contrast(radial_contrast, vec4(0.0)), radial_distortion_cheap_contrast_lerp);

	// Amplify grab screen position: on URP it equals the normalized screen position (Unity convention).
	vec2 grab_uv = vfx_screen_uv(SCREEN_UV) + distortion.xy;
	vec3 scene = impact_scene_color(vec2(grab_uv.x, 1.0 - grab_uv.y));

	// Boost, contrast, invert, desaturate.
	vec4 boosted = vec4(scene, 1.0) * (boost * boost_stream);
	vec4 contrasted = clamp(cheap_contrast(contrast, boosted), 0.0, 1.0);
	vec4 frame = mix(contrasted, 1.0 - contrasted, invert);
	float luminance = dot(frame.rgb, LUMINANCE);
	vec3 desaturated = mix(frame.rgb, vec3(luminance), desaturation);
	float erosion_end = contrast_erosion + contrast_erosion_smoothness;
	float black_white = clamp(smoothstep(contrast_erosion, erosion_end, desaturated.x), 0.0, 1.0);

	// Color LUT indexed by the eroded full luminance.
	float lut_coord = clamp(smoothstep(contrast_erosion, erosion_end, luminance), 0.0, 1.0) * lut_color_amplitude + lut_color_offset;
	vec2 lut_uv = TIME * vec2(lut_color_speed) + vec2(lut_coord);
	vec4 frame_color = mix(vec4(black_white), vfx_sample(lut_color, lut_uv, lut_color_sampling), lut_color_lerp);

	// Core color (follows the invert stream when allowed).
	vec4 core_color = mix(lut_core_color, mix(lut_core_color_inverted, lut_core_color, invert), lut_core_can_invert);

	// LUT core mask: sampled along the radius, panned, offset per particle and distorted by the core noise.
	vec2 core_uv = TIME * vec2(lut_core_speed) + vec2((1.0 - polar.y * lut_core_amplitude) + lut_core_offset);
	vec2 core_noise_uv = TIME * lut_core_noise_speed.xy
			+ quantized_polar(polar, lut_core_quantize_uv_radius) * vec2(lut_core_noise_size.x * noise_size, lut_core_noise_size.y);
	float core_noise = clamp(impact_sample_grad(noise_texture, core_noise_uv, uv_dx, uv_dy, noise_texture_sampling).r, 0.0, 1.0);
	float core_distortion = clamp(clamp(core_noise * radial_falloff, 0.0, 1.0) * lut_core_distort_amount, 0.0, 1.0);
	float core_mask = impact_sample_grad(lut_core_mask, (core_uv + lut_core_pan) + core_distortion, uv_dx, uv_dy, lut_core_mask_sampling).r;

	vec4 with_core = mix(frame_color, mix(frame_color, core_color, core_mask), lut_core_lerp);
	vec4 tinted = vfx_color * with_core;
	vec4 color = mix(tinted, mix(tinted, core_color, core_mask), lut_core_over_particle_color_lerp);

	// Radial opacity mask of the quad.
	float mask_distance = clamp((length(uv * 2.0 - 1.0) - mask_radius) * mask_hardness, 0.0, 1.0);
	float mask = smoothstep(mask_erosion, mask_erosion + mask_erosion_smoothness, clamp(1.0 - mask_distance, 0.0, 1.0));
	float alpha = clamp(vfx_color.a * clamp(mask, 0.0, 1.0), 0.0, 1.0);
	VFX_OUTPUT(color.rgb, alpha);
}

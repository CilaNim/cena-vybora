shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform float warmth : hint_range(-0.5, 0.5) = 0.0;
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform float sepia : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.15;
uniform float grain : hint_range(0.0, 0.3) = 0.0;
uniform float dream_mix : hint_range(0.0, 1.0) = 0.0;

float pixel_hash(vec2 cell, float t) {
	return fract(sin(dot(cell + vec2(t * 17.3, t * 31.7), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 src = texture(screen_texture, SCREEN_UV);
	vec3 rgb = src.rgb;

	float dm = clamp(dream_mix, 0.0, 1.0);
	float eff_warmth = mix(warmth, 0.0, dm);
	float eff_sat = mix(saturation, 0.05, dm);
	float eff_sepia = mix(sepia, 0.0, dm);
	float eff_vig = mix(vignette, 0.50, dm);

	// Warmth shift for childhood glow vs. low-mind chill.
	rgb.r += eff_warmth * 0.18;
	rgb.g += eff_warmth * 0.05;
	rgb.b -= eff_warmth * 0.16;

	// Saturation adjustment.
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	rgb = mix(vec3(luma), rgb, eff_sat);

	// Subtle sepia grading for elder years.
	vec3 sepia_rgb = vec3(
		dot(rgb, vec3(0.393, 0.769, 0.189)),
		dot(rgb, vec3(0.349, 0.686, 0.168)),
		dot(rgb, vec3(0.272, 0.534, 0.131))
	);
	rgb = mix(rgb, sepia_rgb, eff_sepia);

	// Subtle contrast boost when in dream mode.
	vec3 dream_contrast = clamp((rgb - vec3(0.5)) * 1.12 + vec3(0.5), vec3(0.0), vec3(1.0));
	rgb = mix(rgb, dream_contrast, dm);

	// Pixel-grid film grain scaled by grain and TIME.
	if (grain > 0.001) {
		vec2 cell = floor(SCREEN_UV * vec2(240.0, 420.0));
		float tick = floor(TIME * 12.0) * 0.13;
		float noise = pixel_hash(cell, tick) - 0.5;
		rgb += vec3(noise * grain);
	}

	// Radial vignette darkening corners.
	vec2 centered = SCREEN_UV - vec2(0.5);
	float dist = length(centered) * 1.41421356;
	float vig_mask = smoothstep(0.35, 1.05, dist) * eff_vig;
	rgb *= (1.0 - clamp(vig_mask, 0.0, 0.85));

	COLOR = vec4(clamp(rgb, vec3(0.0), vec3(1.0)), src.a);
}

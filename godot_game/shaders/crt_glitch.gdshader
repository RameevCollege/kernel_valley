shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float glitch_strength : hint_range(0.0, 1.0) = 0.0;
uniform float time : hint_range(0.0, 1000.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	
	if (glitch_strength <= 0.01) {
		COLOR = texture(screen_texture, uv);
	} else {
		// Horizontal line displacement (scanlines)
		float wave = sin(uv.y * 120.0 + time * 18.0) * 0.004 * glitch_strength;
		float offset = 0.006 * glitch_strength;
		
		// Chromatic aberration (RGB channel separation)
		float r = texture(screen_texture, vec2(uv.x + offset + wave, uv.y)).r;
		float g = texture(screen_texture, vec2(uv.x + wave, uv.y)).g;
		float b = texture(screen_texture, vec2(uv.x - offset + wave, uv.y)).b;
		
		// CRT scanlines
		float scanline = sin(uv.y * 600.0) * 0.08 * glitch_strength;
		
		// Random noise glitches
		float noise = 0.0;
		if (glitch_strength > 0.5) {
			noise = (fract(sin(uv.x * 12.9898 + uv.y * 78.233 + time * 43.758) * 43758.5453) - 0.5) * 0.02 * glitch_strength;
		}
		
		vec3 result = vec3(r, g, b) - scanline + noise;
		COLOR = vec4(clamp(result, 0.0, 1.0), 1.0);
	}
}
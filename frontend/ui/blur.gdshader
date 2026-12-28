shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float radius = 14.0;
uniform vec4 tint : source_color = vec4(0.06, 0.06, 0.12, 0.74);

const float GOLDEN_ANGLE = 2.39996;
const int TAPS = 24;

void fragment() {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < TAPS; i++) {
		float dist = sqrt((float(i) + 0.5) / float(TAPS)) * radius * amount;
		float angle = float(i) * GOLDEN_ANGLE;
		vec2 offset = vec2(cos(angle), sin(angle)) * dist * SCREEN_PIXEL_SIZE;
		sum += textureLod(screen_texture, SCREEN_UV + offset, amount).rgb;
	}
	COLOR = vec4(mix(sum / float(TAPS), tint.rgb, tint.a * amount), 1.0);
}

shader_type canvas_item;

// Maps the brightness of the black pieces to the colors of another team
uniform sampler2D palette : repeat_disable, filter_linear;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float brightness = (tex.r + tex.g + tex.b) / 3.0;
	vec3 recolored = texture(palette, vec2(brightness, 0.5)).rgb;
	// Only blues are recolored, so gold details and the rest of a button keep their color
	float keep = smoothstep(-0.1, 0.0, tex.r - tex.b);
	COLOR = vec4(mix(recolored, tex.rgb, keep), tex.a) * tint;
}

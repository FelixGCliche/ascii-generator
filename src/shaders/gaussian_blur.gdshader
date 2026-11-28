shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D input_tex : filter_linear, repeat_disable;
uniform float sigma : hint_range(0.0, 10.0, 0.05) = 1.0;
uniform int axis : hint_range(0, 1) = 0;

const int MAX_RADIUS = 32;

float gaussian_weight (float pos) {
	float k = 1.0/sqrt(2.0 * PI * sigma * sigma);
	float std = exp(-(pos * pos) / (2.0 * sigma * sigma));
	return k * std;
}

void fragment() {

	vec2 direction = vec2(0.0, 1.0);
	if (axis == 0) {
		direction = vec2(1.0, 0.0);
	}

	vec2 px = 1.0 / vec2(textureSize(input_tex, 0));
	int radius = min(int(ceil(3.0 * sigma)), MAX_RADIUS);
	vec3 sum = vec3(0.0);
	vec3 wsum = vec3(0.0);

	for (int i = -radius; i <= radius; i++) {
		float tap = float(i);

		float w = gaussian_weight(tap);
		vec2 uv = UV + direction * px * tap;
		vec3 tex = texture(input_tex, uv).rgb;
		sum += tex * w;
		wsum += w;
	}
	float a = texture(input_tex, UV).a;
	COLOR = vec4(vec3(sum/wsum), a);
	
	if (sigma <= 0.) {
		COLOR = texture(input_tex, UV);
	}
}

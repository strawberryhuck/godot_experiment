shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec2 frame_cell = vec2(0.0);
uniform float grid_size = 8.0;
uniform float depth_slope = 1.732;
uniform float foot_offset = 1.187;
void vertex() {
	// Orthographic billboard: preserve projected XY, use upright-plane depth.
	vec4 center = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vec3 point = center.xyz + vec3(VERTEX.xy, (VERTEX.y + foot_offset) * depth_slope);
	POSITION = PROJECTION_MATRIX * vec4(point, 1.0);
}
void fragment() {
	vec4 pixel = texture(atlas, (UV + frame_cell) / grid_size);
	if (pixel.a < 0.5) { discard; }
	ALBEDO = pixel.rgb;
}

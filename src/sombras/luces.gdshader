shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// Luces desenfocadas de fondo, siempre de frente a la cámara.
void vertex() {
	float t = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * t, INV_VIEW_MATRIX[1] * t, INV_VIEW_MATRIX[2] * t, MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = COLOR.rgb * COLOR.rgb * 0.75;
	ALPHA = smoothstep(1.0, 0.82, r) * mix(0.55, 1.0, r);
}

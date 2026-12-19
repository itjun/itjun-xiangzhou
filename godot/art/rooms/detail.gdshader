shader_type canvas_item;
render_mode unshaded;

// 保持家具和门的原图坐标。只在放大时补一点局部对比，限制深浅边缘的光晕。
void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE;
	vec3 base = texture(TEXTURE, UV).rgb;
	float zoom = 1.0 - smoothstep(0.36, 1.0, fwidth(UV.x) / step_uv.x);
	if (zoom > 0.01) {
		vec3 around = texture(TEXTURE, UV - vec2(step_uv.x, 0.0)).rgb;
		around += texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).rgb;
		around += texture(TEXTURE, UV - vec2(0.0, step_uv.y)).rgb;
		around += texture(TEXTURE, UV + vec2(0.0, step_uv.y)).rgb;
		base += clamp(base - around * 0.25, vec3(-0.065), vec3(0.065)) * (zoom * 0.77);
	}
	COLOR = vec4(base, 1.0);
}

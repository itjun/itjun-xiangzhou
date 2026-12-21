shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D grass : source_color, filter_linear, repeat_enable;
uniform sampler2D stones : source_color, filter_linear, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear, repeat_enable;
uniform sampler2D water : source_color, filter_linear, repeat_enable;
uniform sampler2D cliffs : source_color, filter_linear, repeat_enable;
uniform float phase;
uniform vec2 extent;

// 地图通道只记录道路和河岸的轮廓，脚下纹理由世界坐标采样。
uniform float soften = 0.0;

void fragment(){
	vec2 p = UV * extent;
	vec2 ground = p * vec2(1.0,1.23);
	vec3 path = texture(TEXTURE,UV).rgb;
	vec3 turf = texture(grass,ground / 826.0).rgb;
	float border = (turf.r - 0.45) * 0.52;
	float road = path.r + path.g + border;
	// 草地和路面只在交界处混色。纯草地不用取石路、泥路纹理。
	vec3 lawn = vec3(0.0);
	if (road < 0.85) {
		float scatter = texture(grass,ground / 1137.0 + vec2(0.33,0.0)).r;
		lawn = (turf * vec3(0.81,0.87,0.71) + vec3(0.06,0.09,0.13)) * mix(0.79,1.15,scatter);
	}
	vec3 terrain = lawn;
	if (road > 0.15) {
		vec3 pavement = vec3(0.0);
		vec3 dust = vec3(0.0);
		if (path.r > 0.38) {
			pavement = texture(stones,ground/1340.0).rgb * vec3(0.92,0.98,1.16) + vec3(0.02,0.035,0.05);
		}
		if (path.r < 0.78 || road < 0.85) {
			dust = texture(dirt,ground/1516.0).rgb * vec3(0.89,0.89,0.85) + vec3(0.08,0.13,0.12);
		}
		vec3 edge = mix(lawn,dust*0.79,smoothstep(0.15,0.38,road));
		terrain = mix(edge,mix(dust,pavement,smoothstep(0.38,0.78,path.r)),smoothstep(0.48,0.85,road));
	}
	float bank = path.b;
	if (bank>0.01) {
		vec3 rock = texture(cliffs,ground/985.0).rgb;
		vec2 st = ground/870.0;
		vec3 river = texture(water,st + vec2(0.007*sin(st.y*25.0+phase*1.2),-phase*0.037)).rgb;
		river *= mix(vec3(1.35,1.27,1.02),vec3(0.52,0.85,0.98),smoothstep(0.48,0.92,bank));
		float froth = smoothstep(0.41,0.55,bank) * (1.0-smoothstep(0.55,0.65+0.05*sin(phase*3.0+st.y*50.0),bank));
		terrain = mix(terrain,rock,smoothstep(0.18,0.36,bank+border*0.27));
		terrain = mix(terrain,river+froth*vec3(0.39,0.33,0.25),smoothstep(0.45,0.55,bank));
	}
	terrain = mix(terrain,vec3(0.88,0.83,0.64),soften*(1.0-smoothstep(0.05,0.45,bank)));
	COLOR = vec4(terrain,1.0);
}

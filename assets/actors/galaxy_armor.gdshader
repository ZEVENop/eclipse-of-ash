shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D nebula_texture: source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D base_texture: source_color,filter_linear_mipmap,repeat_enable;
void fragment(){
	vec3 iron=texture(base_texture,UV).rgb;
	vec2 uv=UV*1.28+vec2(TIME*0.012,-TIME*0.007);
	vec3 nebula=texture(nebula_texture,uv*.86).rgb;
	float lightness=max(nebula.r,max(nebula.g,nebula.b));
	float pearl=smoothstep(0.40,0.86,lightness);
	ALBEDO=mix(iron,nebula,0.53+pearl*.28);
	EMISSION=vec3(0.23,0.12,0.52)*lightness*.15+nebula*(.28+pearl*.43);
	ROUGHNESS=mix(.29,.51,pearl);
	METALLIC=.52;
}

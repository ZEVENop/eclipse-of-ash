shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform vec4 tint : source_color=vec4(.18,.045,.60,1.0);
uniform float metallic_mix=.38;
uniform vec4 hot_tint : source_color=vec4(.18,.62,1.0,1.0);
uniform sampler2D astral_atlas : source_color, repeat_enable, filter_linear_mipmap;
void fragment(){
 // A seamless authored star atlas and moving nebula layers cost just two
 // filtered texture fetches, independent of view/actor scale.
 vec2 uv=UV*vec2(1.6,2.3);
 vec3 a=texture(astral_atlas,uv+vec2(TIME*.024,-TIME*.046)).rgb;
 vec3 b=texture(astral_atlas,uv*1.68+vec2(-TIME*.020,TIME*.018)).rgb;
 float flow=pow(a.b*.69+b.b*.31,2.4);
 float cloud=smoothstep(.12,.68,a.r*.76+b.r*.24);
 float twinkle=.78+.22*sin(TIME*2.0+UV.y*32.0);
 float star=pow(max(a.g,b.g*.62),1.45)*twinkle;
 vec3 nebula=mix(tint.rgb,hot_tint.rgb,flow);
 float rim=pow(clamp(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),2.5);
 ALBEDO=vec3(.012,.006,.03)+nebula*(cloud*.68+flow*.38)+vec3(.8,.9,1.0)*star*.7;
 EMISSION=nebula*(cloud*.87+flow*.72)+vec3(.82,.88,1.0)*star*2.25+hot_tint.rgb*rim*.38;
 ROUGHNESS=.44;METALLIC=metallic_mix;
}

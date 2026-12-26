shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform vec4 midnight : source_color = vec4(0.015,0.010,0.035,1.0);
uniform vec4 violet : source_color = vec4(0.25,0.08,0.47,1.0);
uniform vec4 cyan : source_color = vec4(0.12,0.38,0.67,1.0);
uniform float shimmer_speed = 0.075;
float hash2(vec2 p) {
	p=fract(p*vec2(123.34,456.21));
	p+=dot(p,p+45.32);
	return fract(p.x*p.y);
}
float noise2(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);
}
float star_layer(vec2 p,float epoch,float density) {
	vec2 c=floor(p), q=fract(p)-vec2(hash2(c+vec2(1.7,2.3)),hash2(c+vec2(4.1,9.2)));
	float h=hash2(c+vec2(2.3,0.1));
	float size=mix(0.065,0.18,h*h);
	float star=(1.0-smoothstep(size*0.3,size,length(q)))*step(density,h);
	return star*(0.62+0.38*sin(epoch*2.0+h*28.0));
}
void fragment() {
	vec2 p=UV*vec2(4.6,4.0);float t=TIME*shimmer_speed;
	float dust=noise2(p+vec2(t*0.22,-t*0.13))*0.55+noise2(p*2.04+vec2(-t*0.16,t*0.10))*0.30+noise2(p*4.06)*0.15;
	float band=exp(-pow((UV.y-0.52+0.16*sin(UV.x*7.5+t*0.36))*3.3,2.0));
	float mist=smoothstep(0.23,0.77,dust)*band;
	vec3 nebula=mix(violet.rgb,cyan.rgb,smoothstep(0.22,0.71,noise2(p*0.78+vec2(t*0.14,0))));
	float star=star_layer(UV*32.0,TIME*0.7,0.69)+star_layer(UV*59.0,TIME*0.5,0.91)*0.45;
	float stitch=0.92+0.08*sin(UV.x*480.0)*sin(UV.y*460.0);
	ALBEDO=(midnight.rgb+nebula*mist*0.90+vec3(0.82,0.88,1.0)*star*0.75)*stitch;
	EMISSION=nebula*mist*0.30+vec3(0.58,0.76,1.0)*star*0.9;
	ROUGHNESS=0.9;
	METALLIC=0.02;
}

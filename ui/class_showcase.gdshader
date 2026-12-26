shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D sky_tex: source_color,filter_linear_mipmap;
void fragment(){
	vec2 q=UV-vec2(.5);
	vec3 sky=texture(sky_tex,UV*.44+vec2(.22+TIME*.001,.18)).rgb;
	float vignette=1.0-smoothstep(.15,.69,length(q));
	float halo=exp(-dot(q,q)*11.5);
	ALBEDO=sky*(.08+.28*vignette)+vec3(.025,.018,.08)+vec3(.055,.055,.17)*halo;
}

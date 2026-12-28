shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert, specular_schlick_ggx;

// Existing authored real twig atlas, UVs, instanced geometry and normals.
// The branch-end card root stays fixed; only soft leaf tips follow wind.
uniform sampler2D twig_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 leaf_tint : source_color = vec4(.73,.85,.68,1.);
uniform float wind_clock = 0.0;
uniform float daylight = 1.0;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float tip = clamp((.998-UV.y)/.996, 0.0, 1.0);
	float flex = tip * tip;
	// Broad gust phase is correlated across the grove, fine flutter differs
	// by the actual card position. No per-instance uniforms or CPU motion.
	float phase = dot(root.xz, vec2(.20,.13)) + dot(VERTEX.xz, vec2(.71,.37));
	float gust = sin(wind_clock*1.44 + phase)*.72 + sin(wind_clock*.63 + phase*.51)*.28;
	float flutter = sin(wind_clock*3.25 + phase*1.8);
	vec3 wind = vec3(.74,0.,.67);
	vec2 local_wind = vec2(dot(normalize(MODEL_MATRIX[0].xyz), wind), dot(normalize(MODEL_MATRIX[2].xyz), wind));
	VERTEX.xz += local_wind * (.105*gust*flex);
	VERTEX.y += (.034*gust+.019*flutter)*flex;
}

void fragment() {
	vec4 texel = texture(twig_atlas, UV);
	// Do not change the atlas alpha, the original twig silhouettes, or
	// the scissor threshold. Subdued natural color only in daylight.
	float lum = dot(texel.rgb, vec3(.25,.62,.13));
	vec3 natural = mix(texel.rgb,vec3(lum),.17*daylight);
	natural *= mix(vec3(1.),vec3(.92,.90,.79),daylight);
	ALBEDO = natural * leaf_tint.rgb * COLOR.rgb;
	ROUGHNESS = .96;
	METALLIC = 0.;
	SPECULAR = .10;
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = .37;
	// Replicate the original alpha-tested lens-clearance intent for the
	// new material, using a stable ordered pixel dither without blending.
	float d=length(VERTEX);
	if (d < 3.0) {
		float a = smoothstep(1.20,3.0,d);
		vec2 cell = mod(floor(FRAGCOORD.xy),4.0);
		float mask = fract(cell.x*.5+cell.y*.25+floor(cell.x*.5)*.125+floor(cell.y*.5)*.0625);
		if (a < mask) discard;
	}
}

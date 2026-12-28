shader_type spatial;
// Obsidian stone with an irregular mineral-vein network, continuous through
// the individual modelled flagstones. Three existing texture reads on high.
uniform sampler2D stone:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D rough:repeat_enable,filter_linear_mipmap;
uniform float detail_gain=1.0;
uniform float substrate_strength=1.0;
uniform float village_stone=0.0;
// Guided-story art profile; existing world modes retain the exact original.
uniform float story_stone_realism=0.0;
uniform float simple_day_mineral=0.0;
varying vec3 wp;
varying vec3 wn;
varying vec4 tile;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wn=normalize(mat3(MODEL_MATRIX)*NORMAL);
	tile=COLOR;
}
void fragment(){
	const mat2 rot=mat2(vec2(.92388,.38268),vec2(-.38268,.92388));
	vec2 uv=rot*wp.xz*.31;
	vec3 col=texture(stone,uv).rgb;
	float gray=dot(col,vec3(.299,.587,.114));
	float face=smoothstep(.075,.31,gray);
	float top=smoothstep(.15,.9,tile.g);
	// Lift the dark mineral substrate without creating bright glossy
	// white splotches. A fine midtone range remains readable at night.
	vec3 basalt=mix(vec3(.046,.052,.066),vec3(.102,.119,.141),face);
	// Preserve natural stone, dark crevices and mineral color variation.
	float weather=.84+.16*sin(wp.x*.29+sin(wp.z*.21)*1.6)*sin(wp.z*.30);
	vec3 village=(col*vec3(.40,.42,.43)+vec3(.008,.012,.014))*weather;
	// Two warped mineral contours, with local branch taper and irregular
	// jagged width: static world-scale pattern, no screen-space effects.
	vec2 p=rot*wp.xz;
	float warp=sin(p.x*.93+p.y*1.37)*1.04+sin(p.x*3.8-p.y*2.6)*.29;
	float field=sin(p.x*1.37+p.y*.64+warp+gray*.24);
	float branch=sin(p.y*1.77-p.x*.44+warp*.78+sin(p.x*1.4+p.y*.32)*.61);
	float gate=smoothstep(-.48,.32,sin(p.x*.64-p.y*.48+warp));
	float va=abs(field);
	float vb=abs(branch);
	float aa=clamp(fwidth(field)*.62,.008,.22);
	float ab=clamp(fwidth(branch)*.62,.008,.22);
	float core=max(1.0-smoothstep(.020,.045+aa*.78,va),(1.0-smoothstep(.016,.034+ab*.78,vb))*gate*.76);
	float rim=max(1.0-smoothstep(.045,.17+aa*.78,va),(1.0-smoothstep(.034,.16+ab*.78,vb))*gate);
	float cloud=.42+.58*max(0.0,sin(p.x*.59+p.y*.48+warp));
	vec3 hue=mix(vec3(.06,.21,.95),vec3(.015,.76,.52),smoothstep(.35,.85,cloud));
	float road=(1.0-village_stone)*top;
	// Existing licensed real cobblestone remains readable beneath the same
	// blue/emerald mineral network, instead of uniformly ink-black slabs.
	// Rather than a polished blue tile, expose the fine weathered mineral
	// grain of the licensed stone underneath the existing magical veins.
	vec3 base=basalt*(.91+.27*gray)+col*vec3(.069,.071,.075)+hue*.032*cloud;
	// In the guided story, lift actual weathered mineral grain and temper
	// the magical veins, like light coming from cracks within ancient stone.
	// The original cobalt/emerald network, geometry and other modes remain.
	float grounded=story_stone_realism*(1.0-village_stone);
	vec3 weathered=base*(1.07+.28*gray)+col*vec3(.052,.054,.057)*weather;
	base=mix(base,weathered,grounded);
	ALBEDO=mix(base,village,village_stone)*(.85+.15*tile.r)*mix(.73,1.0,top)*substrate_strength;
	ALBEDO+=hue*rim*.038*road;
	ALBEDO+=col*vec3(.047,.05,.054)*simple_day_mineral*road;
	EMISSION=(base*.17+hue*rim*.23*mix(1.0,.64,grounded)+mix(hue,vec3(.65,.85,1.0),.45)*core*.57*mix(1.0,.78,grounded))*road*mix(1.,.46,simple_day_mineral);
	float grain=texture(rough,uv).r;
	ROUGHNESS=mix(clamp(grain*.14+.82,.82,.96),clamp(grain*.17+.62,.62,.91),village_stone);
	SPECULAR=mix(.13,.25,village_stone);
	METALLIC=mix(.0,.025,village_stone);
	if(detail_gain>.5 && top>.45){
		vec3 map=texture(relief,uv).rgb*2.-1.;
		vec2 bump=transpose(rot)*map.xy;
		float bump_strength=mix(.10,.34,village_stone);
		vec3 n=normalize(wn+vec3(bump.x*bump_strength,0.,bump.y*bump_strength));
		NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	}else if(top<.45){
		NORMAL=normalize((VIEW_MATRIX*vec4(normalize(mix(wn,vec3(0.,1.,0.),.68)),0.)).xyz);
	}
}

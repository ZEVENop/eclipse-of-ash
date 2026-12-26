shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform bool puddle = true;
uniform float astral = 0.0;
void fragment(){
 vec2 p=(UV-.5)*2.;
 float angle=atan(p.y,p.x);
 float radius=length(p);
 float shape=radius+.105*sin(angle*5.+.8)+.061*sin(angle*9.+1.9)+.026*sin(angle*17.+.3);
 if(shape>1.) discard;
 float core=1.-smoothstep(.62,1.,shape);
 float margin=1.-smoothstep(.88,1.,shape);
 float t=TIME;
 float a=sin(UV.x*57.+UV.y*25.+t*.75);
 float b=sin(UV.y*75.-UV.x*14.-t*.6+sin(UV.x*19.)*.6);
 float c=sin(UV.x*103.+UV.y*91.+t*1.2);
 float ripple=.5+.5*(a*b*.66+c*.31);
 float fresnel=pow(1.-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.),4.);
 float glint=pow(max(0.,a*b),9.)*.7+pow(ripple,8.)*.3;
 vec3 wet=mix(vec3(.060,.070,.073),vec3(.22,.27,.30),fresnel*.74+.10*glint);
 vec3 cursed=mix(vec3(.021,.029,.075),vec3(.036,.095,.20),ripple*.28+fresnel*.45);
 ALBEDO=mix(wet,cursed,astral);
 ALPHA=margin*mix(.28+.28*core,.37+.32*core,astral);
 ROUGHNESS=mix(.66,.60,astral);
 SPECULAR=mix(.12,.25,astral);
 METALLIC=0.;
 EMISSION=(1.-astral)*vec3(.012,.018,.024)*(fresnel*.65+glint*.35)*core+astral*(vec3(.009,.023,.061)+vec3(.015,.038,.12)*pow(ripple,4.))*core;
 NORMAL=normalize(NORMAL+vec3(a*.012,b*.008,c*.010));
}

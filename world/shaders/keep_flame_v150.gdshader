shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform bool core_layer=false;
varying float flame_phase;
void vertex(){
 flame_phase=dot(MODEL_MATRIX[3].xyz,vec3(.63,.27,.41));
 float t=UV.y;
 VERTEX.x+=sin(TIME*8.0+flame_phase+t*5.5)*.046*t*t;
 VERTEX.z+=cos(TIME*7.1+flame_phase+t*4.1)*.033*t*t;
}
void fragment(){
 float t=clamp(UV.y,0.,1.);
 float rib=.5+.5*sin(UV.x*37.7+TIME*9.2+t*10.0+flame_phase);
 float ripple=.5+.5*sin(UV.x*18.85-t*18.0+TIME*7.0+flame_phase);
 vec3 base=core_layer?vec3(1.0,.84,.36):vec3(1.0,.49,.095);
 vec3 mid=vec3(1.0,.39,.045);
 vec3 tip=vec3(.68,.10,.009);
 vec3 c=mix(base,mid,smoothstep(.23,.62,t));
 c=mix(c,tip,smoothstep(.58,1.,t));
 c*=mix(.88,1.12,rib);
 ALBEDO=c;
 EMISSION=c*(core_layer?.42:.23);
 float lower=smoothstep(0.,.12,t);
 float upper=1.-smoothstep(.77,1.,t);
 ALPHA=lower*upper*mix(.68,.94,ripple);
}

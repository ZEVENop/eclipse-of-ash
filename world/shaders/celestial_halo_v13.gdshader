shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform bool solar=true;
uniform float atmospheric_warmth=0.0;
uniform float strength=1.0;
void fragment(){
    // Quad side is 5 body radii; the physical disc occupies UV radius .2.
    float r=length(UV-vec2(0.5));
    float outside=smoothstep(0.187,0.207,r);
    float edge=exp(-max(0.0,r-0.198)*53.0);
    float air=exp(-max(0.0,r-0.199)*14.0);
    float end=1.0-smoothstep(0.40,0.50,r);
    vec3 base=solar?mix(vec3(1.0,0.90,0.67),vec3(1.0,0.36,0.11),atmospheric_warmth):mix(vec3(0.61,0.74,0.94),vec3(0.83,0.56,0.36),atmospheric_warmth);
    float glow=solar?(edge*0.44+air*0.12):(edge*0.053+air*0.016);
    ALBEDO=base;
    ALPHA=outside*end*glow*strength;
}

shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

uniform sampler2D photosphere: source_color, filter_linear_mipmap, repeat_enable;
uniform float atmospheric_warmth = 0.0;
uniform float eye_open = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform float mouth_open = 1.0;
uniform float living_strength = 0.115;
varying vec3 surface_position;
void vertex(){surface_position=VERTEX;}
float patch(vec2 p, vec2 center, vec2 axes){
    vec2 v=(p-center)/max(axes,vec2(0.001));
    return 1.0-smoothstep(0.55,1.15,dot(v,v));
}
void fragment(){
    vec3 n=normalize(surface_position);
    vec2 uv=vec2(atan(n.x,n.z)/TAU+0.5,acos(clamp(n.y,-1.0,1.0))/PI);
    // Slow differential longitudinal drift and actual granular convection;
    // no chunky spikes or an opaque black rock face on the solar globe.
    uv.x+=TIME*0.0009*(1.0-0.32*n.y*n.y);
    float gran=texture(photosphere,uv).r;
    float fine=texture(photosphere,uv*vec2(1.0,1.0)+vec2(TIME*0.003,sin(TIME*0.29+uv.x*32.0)*0.004)).r;
    float surface_mix=gran*0.86+fine*0.14;
    float mu=clamp(n.z,0.0,1.0);
    // Approximate visible-light solar limb darkening; hotter white core.
    float limb=0.57+0.43*pow(mu,0.5);
    vec3 noon=vec3(1.0,0.89,0.62);
    vec3 low=vec3(1.0,0.28,0.055);
    vec3 spectral=mix(noon,low,atmospheric_warmth*0.84);
    // Filmic exposure retains the photospheric texture instead of clipping
    // the entire disc to opaque white; brightest cells still glow.
    float brightness=0.54+0.94*surface_mix;
    // Faint living sunspot shape: same motif, naturally embedded in the
    // photosphere and visible when zooming in, not a separate cartoon mask.
    vec2 p=n.xy;
    vec2 eye_axes=vec2(0.10,0.021+0.025*eye_open);
    float eye=patch(p,vec2(-0.26,0.16)+gaze*0.30,eye_axes)+patch(p,vec2(0.26,0.16)+gaze*0.3,eye_axes);
    float x=p.x/0.30;
    float smile=(1.0-smoothstep(0.66,1.10,abs(x)))*(1.0-smoothstep(0.013,0.040*mouth_open,abs(p.y+0.26-0.085*x*x)));
    brightness*=1.0-living_strength*(eye+0.7*smile);
    ALBEDO=spectral*brightness*limb;
}

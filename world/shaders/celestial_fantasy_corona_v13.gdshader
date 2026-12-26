shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D granules: source_color, filter_linear_mipmap, repeat_enable;
uniform bool half_eclipse=false;
uniform vec3 corona_tint=vec3(1.0,0.30,0.09);
void fragment(){
    vec2 p=UV-vec2(.5);
    float r=length(p);
    float theta=atan(p.y,p.x);
    // A hot chromospheric rim and curved radial streamers in the rare
    // supernatural eclipse; fade continuously into the sky, not 3D spikes.
    float edge=smoothstep(.294,.309,r);
    float t=TIME*.16;
    float curl=theta+sin(theta*3.0-t+r*17.0)*.13;
    float filament=pow(max(0.0,.5+.5*sin(curl*7.0+sin(curl*3.0+t)*2.0)),2.5);
    float grain=texture(granules,vec2(curl/TAU+.5+t*.009,r*1.7-t*.05)).r;
    float rim=exp(-max(0.0,r-.307)*52.0);
    float radial=exp(-max(0.0,r-.308)*16.0);
    float end=1.0-smoothstep(.43,.5,r);
    float side=half_eclipse?smoothstep(-.13,.08,-p.x):1.0;
    vec3 col=mix(corona_tint,vec3(1.0,.77,.38),rim*.68);
    ALBEDO=col;
    ALPHA=edge*end*side*(rim*.68+radial*(.14+.44*filament)*(.7+.3*grain));
}

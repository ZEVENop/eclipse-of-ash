shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform sampler2D lunar_color: source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lunar_relief: filter_linear_mipmap, repeat_enable;
uniform sampler2D authored_surface: source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 dark_tint=vec3(.43,.46,.64);
uniform vec3 light_tint=vec3(.91,.92,1.0);
uniform int kind=0; // 0 silver crescent; 1 twilight eclipse; 2 obsidian eclipse
uniform bool is_lid=false;
varying vec3 local_pos;
varying vec3 local_normal;
void vertex(){local_pos=VERTEX;local_normal=NORMAL;}
float crater(vec2 p,vec2 c,vec2 a){vec2 q=(p-c)/a;return exp(-dot(q,q));}
void fragment(){
    vec3 d=normalize(local_pos+vec3(0.0,0.0,.0001));
    vec2 geo=vec2(atan(d.x,d.z)/TAU+.5,acos(clamp(d.y,-1.,1.))/PI);
    vec3 regolith=texture(lunar_color,geo).rgb;
    vec3 relief=texture(lunar_relief,geo).rgb*2.-1.;
    vec3 old=texture(authored_surface,UV).rgb;
    vec3 east=normalize(vec3(d.z,.002,-d.x));
    vec3 south=-normalize(cross(d,east));
    vec3 n=normalize(local_normal+east*relief.x*.54+south*relief.y*.54);
    // Smooth weathered mineral transition, not a pixelated two-colour seam.
    float transition=smoothstep(-.72,.72,local_pos.x+regolith.r*.24-.11);
    vec3 tint=dark_tint;
    if(kind==0){tint=mix(dark_tint,light_tint,.58);}
    else if(kind==1){tint=mix(dark_tint,light_tint,transition);}
    vec3 base=pow(max(regolith,vec3(.003)),vec3(1.15))*tint;
    base=mix(base,old*tint,.12);
    // One cool key and faint backscatter emulate light from a celestial source.
    float key=max(dot(n,normalize(vec3(-.44,.55,.70))),0.);
    float rim=pow(max(0.,1.-abs(n.z)),3.);
    float fill=.18+.77*key;
    vec2 p=local_pos.xy/(kind==0?2.15:2.05);
    if(kind==0){p.x+=.45;}
    float eye=crater(p,vec2(-.32,.19),vec2(.24,.103))+crater(p,vec2(.32,.19),vec2(.24,.103));
    float brow=crater(p,vec2(-.32,.30),vec2(.25,.05))+crater(p,vec2(.32,.30),vec2(.25,.05));
    float maw=crater(p,vec2(0.,-.36),vec2(.42,.11));
    float nose=crater(p,vec2(-.10,-.18),vec2(.045,.054))+crater(p,vec2(.10,-.18),vec2(.045,.054));
    // Dark, weathered sockets / fissured mouth. Front-only prevents artifacts
    // on the far hemisphere when a player approaches from a side angle.
    float front=smoothstep(.15,.65,d.z);
    float occlusion=1.-front*clamp(eye*.52+maw*.43+nose*.25,0.,.69);
    if(is_lid)occlusion*=.78;
    vec3 rim_light=vec3(.09,.15,.27);
    if(kind==2){rim_light=vec3(.34,.086,.028);}else if(kind==1){rim_light=vec3(.30,.13,.05);}
    ALBEDO=max(base*(fill+.055*brow*front)*occlusion+rim_light*rim*.30,vec3(.001));
}

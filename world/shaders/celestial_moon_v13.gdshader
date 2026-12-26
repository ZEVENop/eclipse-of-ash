shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

uniform sampler2D lunar_color: source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lunar_relief: filter_linear_mipmap, repeat_enable;
uniform vec3 light_local = vec3(-0.30, 0.16, 0.94);
uniform float atmospheric_warmth = 0.0;
uniform float living_strength = 0.16;
uniform float eye_open = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform float mouth_open = 1.0;
uniform float libration = 0.0;
uniform vec3 rock_tint = vec3(1.0, 0.99, 0.97);
varying vec3 surface_position;

void vertex() {
    surface_position = VERTEX;
}

float ellipse(vec2 p, vec2 center, vec2 axes) {
    vec2 q=(p-center)/max(axes,vec2(0.001));
    return 1.0-smoothstep(0.76,1.15,dot(q,q));
}

void fragment() {
    vec3 n=normalize(surface_position);
    // Real global lunar albedo/elevation data in longitude / latitude.
    vec2 geo=vec2(atan(n.x,n.z)/TAU+0.5+libration,acos(clamp(n.y,-1.0,1.0))/PI);
    vec3 albedo=texture(lunar_color,geo).rgb;
    vec3 relief=texture(lunar_relief,geo).rgb*2.0-1.0;
    vec3 east=normalize(vec3(n.z,0.001,-n.x));
    vec3 south=-normalize(cross(n,east));
    vec3 rocky=normalize(n + east*relief.x*0.39 + south*relief.y*0.39);
    float mu=max(0.0,n.z);
    float incident=dot(rocky,normalize(light_local));
    float lit=smoothstep(-0.035,0.10,incident);
    // Moon is diffusely scattering regolith: a near-full disc remains
    // broadly bright without the strong Lambertian dark edge of painted stone.
    float scatter=clamp(2.0*max(0.0,incident)/(max(0.0,incident)+mu+0.12),0.0,1.10);
    float illumination=0.029+lit*(0.46+scatter*0.52);
    float rim=0.83+0.17*sqrt(mu);
    vec3 color=pow(max(albedo,vec3(0.004)),vec3(1.26))*illumination*rim*1.24*rock_tint;
    // The old living demon is retained as shallow shifting crater relief,
    // not glossy floating cartoon teeth. At ordinary distance it reads as
    // the Moon's dark mare and, with inspection, as a face in the regolith.
    vec2 p=n.xy;
    float blink_height=0.035+0.024*eye_open;
    float e1=ellipse(p,vec2(-0.24,0.15),vec2(0.13,blink_height));
    float e2=ellipse(p,vec2(0.24,0.15),vec2(0.13,blink_height));
    float brows=ellipse(p,vec2(-0.24,0.202),vec2(0.17,0.055))+ellipse(p,vec2(0.24,0.202),vec2(0.17,0.055));
    float pupils=ellipse(p,vec2(-0.24,0.15)+gaze,vec2(0.033,blink_height*.75))+ellipse(p,vec2(0.24,0.15)+gaze,vec2(0.033,blink_height*.75));
    float x=p.x/0.31;
    float canyon_y=-0.27+0.09*x*x;
    float maw=(1.0-smoothstep(0.68,1.04,abs(x)))*(1.0-smoothstep(0.015,0.055*mouth_open,abs(p.y-canyon_y)));
    float wear=0.75+0.25*clamp(albedo.r*1.4,0.0,1.0);
    color*=1.0-living_strength*wear*(e1+e2+maw*0.84+brows*0.35+pupils*0.32);
    vec3 warm=vec3(1.00,0.71,0.47);
    color*=mix(vec3(1.0),warm,atmospheric_warmth);
    ALBEDO=color;
}

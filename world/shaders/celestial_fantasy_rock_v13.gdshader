shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform sampler2D lunar_color: source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D authored_surface: source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 rock_tint=vec3(0.78,0.84,0.98);
uniform float tint_strength=0.72;
varying vec3 local_pos;
varying vec3 local_normal;
void vertex(){local_pos=VERTEX;local_normal=NORMAL;}
void fragment(){
    vec3 d=normalize(local_pos+vec3(0.0,0.0,0.0001));
    vec2 geo=vec2(atan(d.x,d.z)/TAU+0.5,acos(clamp(d.y,-1.0,1.0))/PI);
    vec3 regolith=texture(lunar_color,geo).rgb;
    vec3 old=texture(authored_surface,UV).rgb;
    // Photographed rocky basins dominate the sculpted fantasy silhouette;
    // retain a measured fraction of its original crystalline color treatment.
    vec3 base=mix(old,regolith*rock_tint, tint_strength);
    float diffuse=0.31+0.69*max(0.0,dot(normalize(local_normal),normalize(vec3(-0.34,0.37,0.86))));
    ALBEDO=pow(max(base,vec3(.005)),vec3(1.06))*diffuse*.99;
}

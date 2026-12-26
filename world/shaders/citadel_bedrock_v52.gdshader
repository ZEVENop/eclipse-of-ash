shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone_tex:source_color,repeat_enable,filter_linear_mipmap;
uniform float night_fill=1.0;
varying vec3 local_pos;
varying vec3 world_normal;
varying vec3 wp;
void vertex(){local_pos=VERTEX;wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_normal=normalize(mat3(MODEL_MATRIX)*NORMAL);}
void fragment(){
 vec3 weights=pow(abs(normalize(world_normal)),vec3(4.));weights/=max(weights.x+weights.y+weights.z,.001);
 vec3 rock=texture(stone_tex,wp.yz*.19).rgb*weights.x+texture(stone_tex,wp.xz*.19).rgb*weights.y+texture(stone_tex,wp.xy*.19).rgb*weights.z;
 float seam_wave=local_pos.y*1.65+sin(local_pos.x*.31)*.44+cos(local_pos.z*.40)*.51+rock.r*2.2;
 float stratum=smoothstep(.50,.93,abs(sin(seam_wave)));
 float fractured=1.-smoothstep(.025,.12,abs(sin(local_pos.x*.78+local_pos.z*.43+local_pos.y*.17+rock.g*5.)));
 vec3 base=rock*mix(vec3(.54,.55,.63),vec3(.34,.35,.43),stratum*.64)+vec3(.013,.015,.021);
 base*=1.-fractured*.22;
 ALBEDO=base;ROUGHNESS=.88;SPECULAR=.22;
 // Mild baked nocturnal mineral bounce, only visible at night. No emissive
 // outlines or fake windows; strata and irregular actual rock carry the detail.
 EMISSION=base*vec3(.24,.31,.60)*night_fill*.47;
}

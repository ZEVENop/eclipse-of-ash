shader_type spatial;
uniform sampler2D ground_tex: source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_tex: source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rocky_ground_tex: source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D soil_normal: hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D rock_normal: hint_normal,repeat_enable,filter_linear_mipmap;
uniform float detail_gain=1.0;
// Existing credited CC0 leafy-grass scan, localized to guided hamlet soil.
uniform sampler2D hamlet_grass: source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D hamlet_normal: hint_normal,repeat_enable,filter_linear_mipmap;
uniform float story_meadow_surface=0.0;
// Close flat woodland floor from existing licensed scans in Simple modes.
uniform float simple_woodland_surface=0.0;
varying vec4 weights;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex(){weights=COLOR;world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_normal=normalize(mat3(MODEL_MATRIX)*NORMAL);
 // Geometry uses world planar UV. Construct its tangent axes analytically;
 // no extra mesh data or per-chunk CPU tangent build.
 vec3 t=vec3(1.0,0.0,0.0)-NORMAL*dot(NORMAL,vec3(1.0,0.0,0.0));
 if(length(t)<0.01){t=vec3(0.0,0.0,1.0)-NORMAL*dot(NORMAL,vec3(0.0,0.0,1.0));}
 TANGENT=normalize(t);BINORMAL=normalize(cross(TANGENT,NORMAL));}
vec3 triplanar_rock(vec3 p,vec3 n,float scale){
 vec3 w=pow(abs(n),vec3(3.0));w/=max(w.x+w.y+w.z,0.0001);
 return texture(rock_tex,p.zy*scale).rgb*w.x+texture(rock_tex,p.xz*scale).rgb*w.y+texture(rock_tex,p.xy*scale).rgb*w.z;
}
void fragment(){
    vec3 earth=texture(ground_tex,UV).rgb;
    vec3 n=normalize(world_normal);
    vec3 rocky=triplanar_rock(world_pos,n,0.38);
    if(detail_gain>.75){vec3 detail=triplanar_rock(world_pos,n,1.12);rocky=mix(rocky,detail,.27);}
    float grit=earth.r*0.65+0.19;
    float vertical=smoothstep(0.20,0.68,1.0-abs(n.y));
    float dist=distance(world_pos,CAMERA_POSITION_WORLD);
    float near_detail=1.0-smoothstep(38.0,68.0,dist);
    // Natural scanned stone on flat soil, lichen rock on the true cliffs;
    // distant hills avoid additional normal/ground lookups in low quality.
    if(detail_gain>.55 && near_detail>0.01 && vertical<0.95){
     vec3 ground_rubble=texture(rocky_ground_tex,world_pos.xz*.30).rgb;
     rocky=mix(rocky,ground_rubble,(1.0-vertical)*near_detail*.70);
    }
    float canyon=smoothstep(112.0,145.0,-world_pos.z)*(1.0-smoothstep(248.0,282.0,-world_pos.z));
    float dark_depth=1.0-weights.a;
    float stone=clamp(max(weights.r*1.10+earth.r*.12,vertical)+canyon*dark_depth*.92,0.0,1.0);
    // Off the main road the old vertex rock weight starts at .64
    // even on flat valley soil. Keep rock on real slopes and ravines,
    // but reveal broad irregular woodland earth/heath on flat benches.
    // All geometry/collision/road masks stay exact; no extra texture fetch.
    float woodland=(1.0-smoothstep(.05,.27,vertical))*smoothstep(.44,.76,weights.r)*(1.0-smoothstep(.1,.30,weights.b))*(1.0-canyon*dark_depth);
    float macro_hummock=.5+.5*sin(world_pos.x*.073+world_pos.z*.031+weights.g*2.4)*sin(world_pos.z*.067-world_pos.x*.024+earth.g*1.4);
    float turf_patch=smoothstep(.27,.76,weights.g*.47+macro_hummock*.40+earth.g*.13);
    stone=mix(stone,min(stone,.25+.49*(1.0-turf_patch)),woodland*.90);
    float moss_pattern=smoothstep(.22,.60,earth.r+weights.g*.26);
    vec3 grass=mix(vec3(.074,.094,.046),vec3(.12,.165,.077),moss_pattern);
    float ground_break=.83+.17*sin(world_pos.x*.43+earth.g*3.4)*sin(world_pos.z*.51+earth.r*3.6);
    vec3 leaf_litter=earth*vec3(.24,.22,.15);
    vec3 lo=(grass*(.62+earth.r*1.48)+leaf_litter*.33)*ground_break;
    lo=mix(lo,lo*vec3(.86,1.18,.79)+earth*vec3(.042,.058,.021),woodland*turf_patch*.68);
    vec3 hi=rocky*vec3(.41,.46,.56)+vec3(.026,.029,.042);
    hi=mix(hi,rocky*vec3(.36,.40,.33)+vec3(.027,.030,.018),woodland*turf_patch*.46);
    vec3 dirt=vec3(.21,.17,.13)*(grit+.30);
    vec3 terrain=mix(mix(lo,hi,stone),dirt,smoothstep(.1,.9,weights.b)*(1.0-vertical));
    terrain*=mix(.35,1.0,weights.a);
    float strata=.91+.09*sin(world_pos.y*1.7+rocky.r*5.0);
    terrain*=mix(1.0,strata,stone*canyon);
    float lake_garden=1.0-smoothstep(.82,1.30,length(vec2((world_pos.x+68.0)/52.0,(world_pos.z-132.0)/39.0)));
    float grass_ring=lake_garden*smoothstep(-.4,1.2,world_pos.y)*(1.0-vertical);
    terrain=mix(terrain,grass*(.68+earth.r*.9)*vec3(.85,1.30,.73),grass_ring*.65);
    // Reuse the SAME CPU ravine outline, purely to color wet cliffs and
    // organic moss. No elevation, collision or shoreline mask changes.
    float xx=world_pos.x;
    float river_center=-61.+5.5*sin(xx*.030)+2.8*sin(xx*.067);
    float taper=1.-smoothstep(137.,178.,abs(xx));
    float river_width=.8+(13.4+2.5*sin(xx*.049)+2.*cos(xx*.067))*taper;
    float bank_ratio=abs(world_pos.z-river_center)/max(.8,river_width);
    float ravine=(1.-smoothstep(151.,182.,abs(xx)))*smoothstep(.73,.97,bank_ratio)*(1.-smoothstep(1.32,1.94,bank_ratio));
    float exposed=smoothstep(-5.85,-5.25,world_pos.y);
    float wet=ravine*exposed*(1.-smoothstep(-3.6,1.5,world_pos.y));
    // Mineral grain and old soil texture break the moss into torn patches,
    // avoiding smooth solid-green banks or luminous flat colored strips.
    float patch_wave=.5+.5*sin(world_pos.x*.48+world_pos.z*.31+rocky.r*9.)*sin(world_pos.z*.63+world_pos.y*.47+earth.g*8.);
    float patch=smoothstep(.20,.61,earth.r*.68+rocky.g*.26+patch_wave*.24);
    float moss=ravine*exposed*patch*(.38+.62*abs(n.y));
    vec3 damp_rock=rocky*vec3(.31,.37,.38)+vec3(.017,.030,.040);
    vec3 moss_rock=mix(vec3(.023,.063,.038),vec3(.065,.145,.075),patch_wave)*(.7+.65*rocky.r);
    terrain=mix(terrain,damp_rock,ravine*exposed*.57+wet*.20);
    terrain=mix(terrain,moss_rock,moss*.73);
    // The guided village has worn, leaf-strewn turf rather than a flat
    // saturated green lawn. Reuse existing licensed terrain scans; only
    // flat small hamlet verges are affected, not paths, cliffs or legacy.
    float meadow=story_meadow_surface*(1.-smoothstep(22.,42.,abs(world_pos.x)))
      *smoothstep(-43.,-33.,world_pos.z)*(1.-smoothstep(49.,63.,world_pos.z))
      *(1.-smoothstep(.08,.43,vertical))*(1.-smoothstep(.10,.65,weights.b));
    if(meadow>.001){
     vec3 leafy=texture(hamlet_grass,world_pos.xz*.54).rgb;
     float clump=.5+.5*sin(world_pos.x*.81+world_pos.z*.28+earth.g*4.)*sin(world_pos.z*.61-world_pos.x*.37+earth.r*3.);
     float worn=smoothstep(.30,.75,clump*.68+earth.r*.38);
     vec3 meadow_tone=leafy*mix(vec3(.22,.35,.21),vec3(.30,.28,.22),worn);
     terrain=mix(terrain,meadow_tone,meadow*(.65+.26*turf_patch));
    }
    // Original forest locations only: close natural dry woodland benches,
    // excluding the physical road, steep cliffs and existing river banks.
    // One extra diffuse read for medium/high only; low retains legacy cost.
    float mossvale=smoothstep(-114.,-108.,world_pos.z)*(1.-smoothstep(-80.,-75.,world_pos.z));
    float thornwood=smoothstep(-46.,-37.,world_pos.z)*(1.-smoothstep(6.,16.,world_pos.z));
    float forest_surface=simple_woodland_surface*max(mossvale,thornwood)
      *(1.-smoothstep(35.,54.,abs(world_pos.x)))
      *(1.-smoothstep(.05,.38,vertical))*(1.-smoothstep(.06,.45,weights.b))
      *(1.-ravine*.80)*near_detail;
    if(detail_gain>.55&&forest_surface>.001){
     vec2 ground_uv=world_pos.xz*.49;
     vec3 leafy=texture(hamlet_grass,ground_uv).rgb;
     float natural_patch=.5+.5*sin(world_pos.x*.31+world_pos.z*.17+earth.r*5.)
        *sin(world_pos.z*.39-world_pos.x*.19+rocky.g*3.);
     float cover=smoothstep(.18,.78,.40*weights.g+.35*natural_patch+.25*leafy.g);
     vec3 moist_loam=earth*vec3(.39,.35,.30);
     vec3 worn_turf=leafy*vec3(.42,.50,.34);
     vec3 scanned= mix(moist_loam,worn_turf,.30+.62*cover);
     terrain=mix(terrain,scanned,forest_surface*.88);
    }else{forest_surface=0.;}
    if(detail_gain>.55&&near_detail>.01&&vertical<.95){
     vec3 mapped=forest_surface>.35?texture(hamlet_normal,world_pos.xz*.49).rgb:
     (stone>.55?texture(rock_normal,world_pos.xz*.30).rgb:
     (meadow>.55?texture(hamlet_normal,world_pos.xz*.54).rgb:texture(soil_normal,UV*1.7).rgb));
     NORMAL_MAP=mix(vec3(.5,.5,1.),mapped,near_detail*(1.-vertical)*mix(.38,.43,forest_surface));
     NORMAL_MAP_DEPTH=1.0;
    }
    ALBEDO=terrain;EMISSION=vec3(.008,.028,.007)*grass_ring+vec3(.004,.014,.008)*moss;
    ROUGHNESS=clamp(.92-detail_gain*stone*.11-wet*.17,.65,.96);
    SPECULAR=mix(.18+detail_gain*stone*.12+wet*.09,.10,forest_surface*.70);
}

shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// One bounded proxy frustum per jaw. The fragment ray integrates a small
// advected turbulent density field, rather than stacking flat sheets or
// additive spheres. Designed for GL Compatibility / GLES3.
uniform sampler3D turbulence : repeat_enable, filter_linear;
uniform vec4 hot_color : source_color = vec4(1.0,0.98,0.76,1.0);
uniform vec4 warm_color : source_color = vec4(1.0,0.61,0.06,1.0);
uniform vec4 edge_color : source_color = vec4(1.0,0.15,0.012,1.0);
uniform vec4 smoke_color : source_color = vec4(0.23,0.15,0.115,1.0);
uniform float clock = 0.0;
uniform float opacity = 1.0;
uniform float physical_aspect = 7.0;
uniform float phase = 0.0;
uniform float terrain_fade=0.0;
uniform float terrain_floor=0.0;
uniform int samples : hint_range(4,12) = 8;
varying vec3 volume_point;
varying vec3 eye_point;
varying vec4 world_y_plane;
const float PROXY_R0=0.20;
const float PROXY_K=0.80;

void vertex() {
 // CylinderMesh is authored along +Y at its mouth, -Y at its end.
 // Swizzle to logical XY radial coords and Z running down the flame.
 volume_point=vec3(VERTEX.x,VERTEX.z,VERTEX.y);
 vec3 local_eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz;
 eye_point=vec3(local_eye.x,local_eye.z,local_eye.y);
 // Map logical sample coordinates to actual world height, without a scene depth copy.
 world_y_plane=vec4(MODEL_MATRIX[0].y,MODEL_MATRIX[2].y,MODEL_MATRIX[1].y,MODEL_MATRIX[3].y);
}

void fragment() {
 float eye_radius=PROXY_R0+PROXY_K*(0.5-eye_point.z);
 bool inside=abs(eye_point.z)<0.5 && length(eye_point.xy)<eye_radius;
 // Draw the entry face only (the exit face only when the eye is inside).
 // Avoid doubling density on the back face.
 if (FRONT_FACING==inside) { discard; }
 vec3 ro=eye_point;
 vec3 rd=normalize(volume_point-ro);
 vec3 inv_rd=1.0/(rd+vec3(0.000001));
 vec3 a=(vec3(-1.0,-1.0,-0.5)-ro)*inv_rd;
 vec3 b=(vec3(1.0,1.0,0.5)-ro)*inv_rd;
 vec3 t0=min(a,b);
 vec3 t1=max(a,b);
 float start=max(max(t0.x,t0.y),max(t0.z,0.0));
 float end=min(min(t1.x,t1.y),t1.z);
 if (end<=start) { discard; }

 // Intersect the convex truncated cone in normalized local space; this
 // concentrates low sample counts near the tight mouth instead of marching
 // empty AABB corners. The radius widens linearly down the proxy.
 float radius0=PROXY_R0+PROXY_K*(0.5-ro.z);
 float radius_delta=-PROXY_K*rd.z;
 float qa=dot(rd.xy,rd.xy)-radius_delta*radius_delta;
 float qb=2.0*(dot(ro.xy,rd.xy)-radius0*radius_delta);
 float qc=dot(ro.xy,ro.xy)-radius0*radius0;
 if (abs(qa)<0.00001) {
  if (abs(qb)>0.00001) {
   float boundary=-qc/qb;
   if (qb>0.0) { end=min(end,boundary); }
   else { start=max(start,boundary); }
  } else if (qc>0.0) { discard; }
 } else {
  float discr=qb*qb-4.0*qa*qc;
  if (discr>=0.0) {
   float r0=(-qb-sqrt(discr))/(2.0*qa);
   float r1=(-qb+sqrt(discr))/(2.0*qa);
   float lo=min(r0,r1);
   float hi=max(r0,r1);
   if (qa>0.0) {
    start=max(start,lo); end=min(end,hi);
   } else {
    float f_start=qa*start*start+qb*start+qc;
    float f_end=qa*end*end+qb*end+qc;
    // The clipped positive-radius cone is convex: at most one side.
    if (f_start<=0.0) {
     if (lo>start && lo<end) { end=lo; }
    } else if (f_end<=0.0) {
     start=max(start,hi);
    } else { discard; }
   }
  } else if (qa>0.0) { discard; }
 }
 if (end<=start+0.00001) { discard; }

 float ds=(end-start)/float(samples);
 // Convert normalized proxy length to its radius units. Optical thickness
 // then looks coherent both side-on and from a down-the-throat view.
 float optical=ds*length(vec3(rd.xy,rd.z*physical_aspect));
 optical=min(optical,0.80);  // prevent a straight axial view from saturating white
 vec3 integrated=vec3(0.0);
 float accum=0.0;
 // Deterministic subpixel dither reduces coarse ray bands without a costly
 // second geometrical layer or temporal history buffer.
 float jitter=fract(52.9829189*fract(dot(floor(FRAGCOORD.xy),vec2(0.06711056,0.00583715))));
 jitter=mix(0.44,0.56,jitter);
 for (int i=0;i<12;i++) {
  if (i>=samples || accum>0.965) { break; }
  vec3 p=ro+rd*(start+(float(i)+jitter)*ds);
  float u=clamp(0.5-p.z,0.0,1.0);
  // Repeated turbulent packets expand into irregular flame tongues rather
  // than a single smooth luminous cone. Keep the exact proxy/reach.
  float pulse=0.90+0.20*sin(u*31.0-clock*19.0+phase)+0.07*sin(u*59.0-clock*27.0-phase);
  float envelope=0.090+0.88*pow(u,0.79)*mix(1.0,pulse,smoothstep(0.05,0.22,u));
  // The injection is tight, then the hot gas expands, curls and dissipates.
  float lateral=0.012+0.15*u;
  vec2 swirl=vec2(sin(u*12.0-clock*9.0+phase),cos(u*9.0-clock*7.0+phase))*lateral*sqrt(u);
  swirl.y-=0.11*u*u; // buoyant gas curls upward as it cools
  vec2 radial_pt=p.xy-swirl;
  // Advect tileable 3-D turbulence outwards. Coarse and detail channels are
  // pre-baked together: exactly one trilinear texture sample per ray step.
  vec3 texcoord=vec3(radial_pt*2.38+vec2(phase*0.11,clock*0.37),u*6.05-clock*5.0+phase*0.15);
  vec2 n=texture(turbulence,texcoord).rg;
  float wobble=(n.x-0.50)*(0.36+1.10*u)+(n.y-0.50)*0.42;
  float radius=length(radial_pt)/max(envelope,0.05);
  float ragged=radius+wobble;
  float edge_band=1.0-smoothstep(0.42+0.15*n.y,0.94,ragged);
  float tongue=smoothstep(0.31,0.76,n.x*0.70+n.y*0.30);
  float core=1.0-smoothstep(0.07,0.45,ragged);
  float tip_fade=1.0-smoothstep(0.62,0.99,u);
  float base_fade=mix(0.83,1.0,smoothstep(0.00,0.04,u));
  float packet=mix(1.0,0.72+0.55*pow(tongue,1.3),smoothstep(0.04,0.32,u));
  float density=edge_band*(0.23+2.05*pow(tongue,1.5)+0.86*core)*packet*tip_fade*base_fade;
  // Dense, very hot injection at the jaw instead of a faint flat stump.
  density*=1.0+2.7*core*(1.0-smoothstep(0.035,0.24,u));
  // Ragged translucent smoke hangs around the cooling final third of the
  // plume, inside the same proxy. It uses the same texture sample.
  float smoke_band=(1.0-smoothstep(0.63,1.10,radius))*(1.0-edge_band*0.66);
  float smoke=smoke_band*smoothstep(0.40,0.78,u)*(1.0-smoothstep(0.86,1.0,u))*smoothstep(0.42,0.82,n.x)*0.34;

  // Falling jets softly dissipate when they meet the sampled local terrain
  // plane. This avoids a hard orange end cap against the ground without a
  // depth-buffer copy, extra samples or separate impact geometry.
  if (terrain_fade>0.5) {
   float ground_clearance=dot(world_y_plane,vec4(p,1.0))-terrain_floor;
   density*=smoothstep(-0.18,1.35,ground_clearance);
   smoke*=smoothstep(-0.08,0.55,ground_clearance);
  }
  float heat=clamp(1.03-radius*0.83-u*0.73+(n.x-0.5)*0.93+(n.y-0.5)*0.36,0.0,1.0);
  vec3 flame=mix(edge_color.rgb,warm_color.rgb,smoothstep(0.12,0.64,heat));
  flame=mix(flame,hot_color.rgb,smoothstep(0.55,0.99,heat));
  // Darker, transparent turbulent valleys alternate with brighter cores.
  flame*=0.70+0.43*tongue+0.12*core;
  vec3 hue=mix(flame,smoke_color.rgb,smoke/(density+smoke+0.0001));
  float alpha=1.0-exp(-(density*2.15+smoke)*optical);
  alpha*=opacity;
  integrated+=hue*alpha*(1.0-accum);
  accum+=alpha*(1.0-accum);
 }
 if (accum<0.015) { discard; }
 ALBEDO=integrated/max(accum,0.001);
 // Preserve visibility when the camera is physically inside the breathed
 // volume. The distant flame remains turbulent and opaque at its core,
 // but near-screen heat must not become a solid orange UI-obscuring wall.
 vec3 world_ray=(MODEL_MATRIX*vec4(rd.x,rd.z,rd.y,0.0)).xyz;
 float entry_metres=start*length(world_ray);
 float close_view=1.0-smoothstep(0.35,2.4,entry_metres);
 ALPHA=accum*mix(1.0,0.47,close_view);
}

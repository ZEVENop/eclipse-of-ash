extends Node3D
## Original torch ambience only while inside the physical Simple Keep.
## Two fixed 3D voices, amortized nearest-source selection and crossfades.
const RADIUS:float=8.5
const UPDATE:float=.22
var voices:Array[AudioStreamPlayer3D]=[]
var assigned:Array[int]=[-1,-1]
var desired:Array[int]=[-1,-1]
var gains:Array[float]=[0.,0.]
var source_positions:PackedVector3Array=PackedVector3Array()
var clock:float=0.
var last_position:=Vector3.INF
var active:bool=false
var stream:AudioStreamWAV
func configure(flames:Array)->bool:
 if not voices.is_empty():return true
 var original:AudioStreamWAV=load("res://assets/sound/keep_fire_loop_v151.wav")
 if original==null:return false
 stream=original.duplicate() as AudioStreamWAV
 stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
 stream.loop_begin=0;stream.loop_end=stream.data.size()/2
 for f in flames:
  if is_instance_valid(f):source_positions.append(f.global_position)
 if source_positions.is_empty():return false
 for i in range(2):
  var a:=AudioStreamPlayer3D.new();a.name="KeepFireSpatialVoice_%d"%i
  a.stream=stream;a.unit_size=3.0;a.max_distance=RADIUS+1.5
  a.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
  a.volume_db=-80.;a.pitch_scale=.97 if i==0 else 1.03
  add_child(a);voices.append(a)
 return true
func stop_all()->void:
 if not active:return
 active=false;clock=0.;last_position=Vector3.INF
 for i in range(voices.size()):
  voices[i].stop();voices[i].volume_db=-80.
  assigned[i]=-1;desired[i]=-1;gains[i]=0.
func _select(p:Vector3)->void:
 var first:=-1;var second:=-1
 var d1:=RADIUS*RADIUS;var d2:=d1
 for i in range(source_positions.size()):
  var d:=p.distance_squared_to(source_positions[i])
  if d<d1:
   second=first;d2=d1;first=i;d1=d
  elif d<d2:second=i;d2=d
 # Keep a still-near existing source when it is within the same nearest pair;
 # stable slot order means no re-start when the two trade places.
 var pair:Array[int]=[first,second]
 for slot in range(2):
  if assigned[slot]>=0 and pair.has(assigned[slot]):
   desired[slot]=assigned[slot];pair.erase(assigned[slot])
  else:desired[slot]=-1
 for slot in range(2):
  if desired[slot]<0 and not pair.is_empty():desired[slot]=pair.pop_front()
func tick(dt:float,p:Vector3,enabled:bool,dialogue:bool=false)->void:
 if not enabled or voices.size()!=2:stop_all();return
 if not active:active=true;clock=UPDATE
 clock+=dt
 if clock>=UPDATE or not last_position.is_finite() or p.distance_squared_to(last_position)>.8*.8:
  clock=0.;last_position=p;_select(p)
 for i in range(2):
  var voice:AudioStreamPlayer3D=voices[i]
  if assigned[i]!=desired[i]:
   gains[i]=move_toward(gains[i],0.,dt*6.)
   if gains[i]<=.001:
    voice.stop();assigned[i]=desired[i]
    if assigned[i]>=0:
     voice.global_position=source_positions[assigned[i]]
     voice.volume_db=-80.
     voice.play(.31 if i==0 else 1.71)
  else:
   gains[i]=move_toward(gains[i],(0.42 if dialogue else 1.) if assigned[i]>=0 else 0.,dt*3.5)
  voice.volume_db=-15.+linear_to_db(maxf(gains[i],.0001))

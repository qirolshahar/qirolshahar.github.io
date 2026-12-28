extends Node3D
const PATHS=preload("res://shirin/streets.gd").PATHS
const PEOPLE=["f02","m07","m03","f06","m02","f09","m15","f11","m05","f05","m17","f07","m14"]
const LIMIT=36
var bodies={}
var routes=[]
var active={}
var spare=[]
var models=[]
var elapsed=0.
var update_in=0.
var previous=Vector3.INF
var rng=RandomNumberGenerator.new()
func prepare():
 rng.seed=19005
 for tag in PEOPLE:models.append(load("res://assets/people/rb_"+tag+".glb"))
 for line in PATHS:
  if get_parent().has_method("build") and line[0].x > -460 and line[0].x < -425 and line[0].z>218 and line[0].z<380:
   if line[0].z>360:
    var xx=-447.3 if line[0].x< -448 else -432.7
    line=[Vector3(xx,2.53,367),Vector3(xx,2.53,590)]
   else:
    line=[line[0],line[0].lerp(line[1],.46)]
  var a=line[0]
  var dir=a.direction_to(line[1])
  var length=a.distance_to(line[1])
  var count=maxi(1,roundi(length/(13.7 if a.z>200 and a.z<225 else 19.)))
  var step=2.*length/count
  var pace=rng.randf_range(.95,1.32)
  var offset=rng.randf()*step
  routes.append([a,dir,length,step,count,pace,offset])
 for i in 10:spare.append(make_person(i))
func make_person(i):
 var p=Ped.new()
 add_child(p)
 p.setup(models[i%models.size()])
 get_parent().finish.dress(p.model)
 var body=preload("res://shirin/walker_body.gd").new()
 body.bind(p)
 add_child(body)
 bodies[p]=body
 p.visible=false
 for part in Car._meshes(p.model):
  part.visibility_range_end=126.
  part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
 return p
func progress(t):
 var k=fposmod(t,48.)
 return t-floor(t/48.)*3.4-clampf(k-40.,0.,3.4)
func sample_path(r,i,t):
 var length=r[2]
 var phase=(i*37+int(r[0].x))%48
 var along=fposmod(r[6]+r[3]*i+sin(i*83.17)*2.3+(progress(t+phase)-progress(phase))*r[5],2.*length)
 var dir=1. if along<length else -1.
 var d=minf(along,2.*length-along)
 var lateral=.36*dir*minf(1.,minf(d,length-d)*.8)+.065*sin(d*.57+i)
 return r[0]+r[1]*d+Vector3(-r[1].z,0.,r[1].x)*lateral
func select_people(eye):
 var options=[]
 for n in routes.size():
  var r=routes[n]
  var d=clampf((eye-r[0]).dot(r[1]),0.,r[2])
  if eye.distance_squared_to(r[0]+r[1]*d)>12000.:continue
  for i in r[4]:
   var point=sample_path(r,i,elapsed)
   var dist=point.distance_squared_to(eye)
   var id=n*1024+i
   if dist<10500.:options.append([dist-(420. if active.has(id) else 0.),id,point])
 options.sort_custom(func(a,b):return a[0]<b[0])
 if options.size()>LIMIT:options.resize(LIMIT)
 var wanted={}
 for entry in options:wanted[entry[1]]=true
 for id in active.keys():
  if not wanted.has(id):
   var old=active[id]
   old.visible=false
   bodies[old].park()
   spare.append(old)
   active.erase(id)
 for entry in options:
  var id=entry[1]
  if active.has(id):continue
  var p=make_person(active.size()) if spare.is_empty() else spare.pop_back()
  var r=routes[id>>10]
  var f=sample_path(r,id%1024,elapsed+.1)-entry[2]
  p.yaw=atan2(f.x,f.z)
  p.model.rotation.y=p.yaw
  p.visible=true
  p.position=entry[2]
  p._anim_time=.035
  p._anim_skip=0
  if p._feet:p._feet.reset()
  p.reset_physics_interpolation()
  bodies[p].spawn(entry[2])
  active[id]=p
func advance(dt,eye):
 elapsed+=dt
 update_in-=dt
 if update_in<=0 or previous.distance_squared_to(eye)>49.:
  select_people(eye)
  update_in=.35
  previous=eye
 for id in active:
  var p=active[id]
  var r=routes[id>>10]
  var dest=sample_path(r,id%1024,elapsed)
  var body=bodies[p]
  if body.position.y<dest.y-4.:body.spawn(dest)
  body.advance(dt,dest)
  if p.state=="knocked":continue
  var v=p.vel
  if v.length_squared()>.03:p.yaw=rotate_toward(p.yaw,atan2(v.x,v.z),dt*4.)
  p.model.rotation.y=p.yaw
  var range2=eye.distance_squared_to(p.position)
  p._anim_time+=dt
  if p._anim_skip<=0:
   p._animate(p._anim_time,p.vel.length()>.2)
   if p._feet and range2<576.:
    p._feet.tick(p._anim_time,p.position.y,p.vel.length())
    p._posture.tick(p._anim_time,p.vel.length(),p.yaw,0.)
   p._anim_time=0.
   p._anim_skip=0 if range2<576. else (2 if range2<2400. else 5)
  else:p._anim_skip-=1

extends RefCounted

# State is in town coordinates. Drawing never changes a walker's destination.
var pos:Vector3
var home:Vector3
var face:String
var shirt:int
var speed=Vector3.ZERO
var phase=0.0
var heard=false
var alert=0.0
var retreat=Vector3.ZERO
var yield_time=0.0
var stride=0.0
var side=1
var patrol=false
var axis=Vector3.RIGHT

func _init(start:Vector3,portrait:String,index:int,pickup=false):
	pos=start
	home=start
	face=portrait
	shirt=index%6
	patrol=pickup
	phase=index*1.61
	side=1 if index%2 else -1
	axis=Vector3.BACK if index%2 else Vector3.RIGHT

func refuge(district,car,away,forward):
	var best=-INF
	var spot=pos
	var radius=3.9 if patrol else 5.2
	for i in 16:
		var dir=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16)
		var candidate=pos+dir*radius
		if not district.valid(candidate,.65) or not district.valid(pos+dir*radius*.5,.5):continue
		var diff=candidate-car.position
		if patrol and pos.distance_to(car.position)<5.8 and diff.length()>5.6:continue
		var edge=minf(absf(candidate.x-roundf(candidate.x/22)*22),absf(candidate.z-roundf(candidate.z/22)*22))
		var score=dir.dot(away)*2.0-absf(edge-4.7)*.72-absf(dir.dot(forward))*2.8
		if diff.length()<3.4:score-=8
		if patrol:score-=absf(diff.length()-5.1)*.95
		if score>best:
			best=score
			spot=candidate
	return spot

func tick(dt,clock,car,district):
	var delta=pos-car.position
	var dist=delta.length()
	var siren=car.siren_active and dist<(15.5 if heard else 13.0)
	var forward=car.velocity.normalized() if car.velocity.length()>1 else car.transform.basis.z
	var away=delta.normalized() if dist>.01 else Vector3.RIGHT*side
	alert=maxf(0,alert-dt)
	yield_time=maxf(0,yield_time-dt)
	if siren and not heard:
		alert=1.3
		retreat=refuge(district,car,away,forward)
		yield_time=1.7
	heard=siren
	if heard:yield_time=maxf(yield_time,.8)
	var dest=home
	if not patrol:dest+=axis*3.3*sin(clock*.41+shirt*1.2+home.x*.27)
	if yield_time>0:dest=retreat
	var desired=(dest-pos)*3.3
	desired=desired.limit_length(5.6 if yield_time>0 else 1.65)
	var emergency=false
	if not car.flight and dist<12:
		var travel=car.velocity*.59
		var closest=car.position+travel*clampf(delta.dot(travel)/maxf(travel.length_squared(),.001),0,1)
		var offset=pos-closest
		var gap=3.9 if siren else 3.1
		if offset.length()<gap:
			emergency=true
			var left=Vector3(forward.z,0,-forward.x)
			var lateral=left*(signf(delta.dot(left)) if absf(delta.dot(left))>.1 else side)
			var escape=(lateral*1.4+away*.7).normalized() if car.velocity.length()>1.0 else away
			desired=escape*clampf((gap-offset.length())*6,3,13)
			if not district.valid(pos+escape*.7,.44):desired=away*7
	for actor in district.traffic:
		var d=pos-actor[0].position
		if d.length()<3.4:desired+=d.normalized()*(3.4-d.length())*5
	speed=speed.lerp(desired,1.0-exp(-dt*(23 if emergency else 10)))
	var step=speed*dt
	if district.valid(pos+Vector3.RIGHT*step.x,.38):pos.x+=step.x
	if district.valid(pos+Vector3.BACK*step.z,.38):pos.z+=step.z
	stride=lerpf(stride,clampf(speed.length()*.5,0,1),1-exp(-14*dt))
	phase+=dt*(3.0+minf(speed.length()*3,13))

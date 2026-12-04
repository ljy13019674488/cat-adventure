class_name TimberMesh
extends RefCounted
const R = preload("res://scripts/build_rules.gd")
var surfaces: Array[SurfaceTool] = []
var counts: Array[int] = []
var materials: Array[Material] = []
var origin = Vector3.ZERO
var cache: Dictionary = {}

func _init() -> void:
	var wood_shader = Shader.new()
	wood_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 base_color : source_color = vec4(0.48,0.25,0.105,1.0);
float hash(vec3 p){ return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }
float noise3(vec3 p){vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
varying vec3 local_pos;
void vertex(){local_pos=VERTEX;}
void fragment(){float fine=noise3(local_pos*vec3(22.0,0.65,22.0));float broad=noise3(local_pos*2.8);ALBEDO=base_color.rgb*(0.78+fine*0.27+broad*0.13);ROUGHNESS=0.88;}
"""
	var wood = ShaderMaterial.new(); wood.shader = wood_shader
	var pale = ShaderMaterial.new(); pale.shader = wood_shader; pale.set_shader_parameter("base_color",Color("b78b56"))
	materials = [wood, pale, material(Color("425259")), material(Color("586970")), material(Color("858779")), material(Color("526951"))]

static func material(color: Color, glow: bool = false) -> StandardMaterial3D:
	var m = StandardMaterial3D.new(); m.albedo_color = color; m.roughness = 0.86
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func begin(p: Vector3) -> void:
	origin = p; surfaces.clear(); counts.clear()
	for m in materials:
		var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(m); surfaces.append(st); counts.append(0)

func tri(a: Vector3,b: Vector3,c: Vector3, mat: int) -> void:
	counts[mat] += 3
	var normal = (b-a).cross(c-a).normalized()
	for p in [a,c,b]:
		surfaces[mat].set_normal(normal); surfaces[mat].add_vertex(p-origin)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,mat: int) -> void:
	tri(a,b,c,mat);tri(a,c,d,mat)

func beam(a: Vector3,b: Vector3,width: float,depth: float,mat: int = 0) -> void:
	var axis = (b-a).normalized()
	var ref = Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var x = axis.cross(ref).normalized(); var z = axis.cross(x).normalized()
	var w = width/2; var d = depth/2; var bevel = minf(w,d)*0.18
	var profile = [Vector2(-w+bevel,-d),Vector2(w-bevel,-d),Vector2(w,-d+bevel),Vector2(w,d-bevel),Vector2(w-bevel,d),Vector2(-w+bevel,d),Vector2(-w,d-bevel),Vector2(-w,-d+bevel)]
	for i in range(8):
		var u:Vector2=profile[i];var v:Vector2=profile[(i+1)%8]
		quad(a+x*u.x+z*u.y,a+x*v.x+z*v.y,b+x*v.x+z*v.y,b+x*u.x+z*u.y,mat)
		tri(a,a+x*v.x+z*v.y,a+x*u.x+z*u.y,mat)
		tri(b,b+x*u.x+z*u.y,b+x*v.x+z*v.y,mat)

func box(pos: Vector3, size: Vector3, mat: int = 0) -> void:
	beam(pos-Vector3.UP*size.y/2,pos+Vector3.UP*size.y/2,size.x,size.z,mat)

func cylinder(a: Vector3,b: Vector3,radius: float,mat: int = 0, sides: int = 10, top_scale: float = 1.0) -> void:
	var axis=(b-a).normalized();var ref=Vector3.UP if absf(axis.dot(Vector3.UP))<0.95 else Vector3.FORWARD
	var x=axis.cross(ref).normalized();var z=axis.cross(x).normalized()
	for i in range(sides):
		var p=x*cos(i*TAU/sides)*radius+z*sin(i*TAU/sides)*radius
		var q=x*cos((i+1)*TAU/sides)*radius+z*sin((i+1)*TAU/sides)*radius
		quad(a+p,a+q,b+q*top_scale,b+p*top_scale,mat)
		tri(a,a+q,a+p,mat);tri(b,b+p*top_scale,b+q*top_scale,mat)

func finish() -> ArrayMesh:
	var mesh = ArrayMesh.new()
	for i in range(surfaces.size()):
		if counts[i] > 0:
			surfaces[i].index();surfaces[i].commit(mesh)
	return mesh

func roof_point(t: float, u: float, outside: float, inside: float, y: float, rise: float) -> Vector3:
	var ap=lerpf(outside,inside,t)
	return Vector3(u*ap*tan(PI/8),y+rise*pow(t,1.55)+0.65*pow(absf(u),5)*pow(1-t,2),ap)

func roof(outside: float,inside: float,y: float,rise: float) -> void:
	for i in range(12):
		for j in range(18):
			var t=i/12.0;var n=(i+1)/12.0;var u=-1+j/9.0;var v=-1+(j+1)/9.0
			quad(roof_point(t,u,outside,inside,y,rise),roof_point(t,v,outside,inside,y,rise),roof_point(n,v,outside,inside,y,rise),roof_point(n,u,outside,inside,y,rise),2 if j%3 else 3)
	for j in range(25):
		var u=-1+j/12.0
		for i in range(10):
			var a=roof_point(i/10.0,u,outside,inside,y,rise)
			var b=roof_point((i+1)/10.0,u,outside,inside,y,rise)
			cylinder(a+Vector3.UP*0.08,b+Vector3.UP*0.08,0.085,3,6)
			if j%2 == 0: cylinder(a-Vector3.UP*0.24,b-Vector3.UP*0.24,0.105,1,6)
		var e=roof_point(0,u,outside,inside,y,rise)
		cylinder(e+Vector3(0,0,-0.04),e+Vector3(0,0,0.15),0.13,2,8)
	for i in range(12):
		var a=roof_point(i/12.0,-1,outside,inside,y,rise)
		var b=roof_point((i+1)/12.0,-1,outside,inside,y,rise)
		cylinder(a+Vector3.UP*0.15,b+Vector3.UP*0.15,0.2,3,8)
	for j in range(12):
		beam(roof_point(0,-1+j/6.0,outside,inside,y,rise)-Vector3.UP*0.22,roof_point(0,-1+(j+1)/6.0,outside,inside,y,rise)-Vector3.UP*0.22,0.23,0.32,1)

func bracket(x: float,z: float,y: float,outward: Vector3,scale_value: float) -> void:
	var side=Vector3(outward.z,0,-outward.x)
	for tier in range(4):
		var center=Vector3(x,y+tier*0.37*scale_value,z)+outward*(tier*0.40*scale_value)
		box(center,Vector3(0.66,0.32,0.66)*scale_value,1)
		var half=(0.66+tier*0.20)*scale_value
		beam(center-side*half+Vector3.UP*0.27*scale_value,center+side*half+Vector3.UP*0.27*scale_value,0.25*scale_value,0.35*scale_value,0)
		beam(center-outward*0.42*scale_value+Vector3.UP*0.29*scale_value,center+outward*0.78*scale_value+Vector3.UP*0.29*scale_value,0.30*scale_value,0.30*scale_value,1)
		for sign_value in [-1,1]:
			box(center+side*half*sign_value+Vector3.UP*0.47*scale_value,Vector3(0.36,0.22,0.36)*scale_value,1)

func module(level: int,kind: int) -> ArrayMesh:
	var id="%d:%d"%[level,kind]
	if cache.has(id): return cache[id]
	begin(R.pivot(level,kind,0))
	if kind == 5:
		cylinder(Vector3(0,61.3,0),Vector3(0,63.0,0),1.0,2,16,0.55)
		cylinder(Vector3(0,62.0,0),Vector3(0,67.3,0),0.16,1,12,0.2)
		for i in range(7): cylinder(Vector3(0,62.8+i*0.46,0),Vector3(0,62.98+i*0.46,0),0.85-i*0.085,1,24,0.72)
	else:
		var outer=R.outer(level);var inner=R.INNER[level];var side=R.SIDE[level];var base=R.BASE[level];var top=R.TOP[level]
		var xs=[-side/2,-side/6,side/6]
		if kind == 0:
			for x in xs:
				cylinder(Vector3(x,base,outer),Vector3(x,base+0.32,outer),0.48,4,12)
				cylinder(Vector3(x,base+0.2,outer),Vector3(x,top,outer),0.32,0,12,0.90)
				box(Vector3(x,top+0.18,outer),Vector3(0.22,0.38,0.25),1)
			var x=-inner*tan(PI/8)
			cylinder(Vector3(x,base,inner),Vector3(x,top,inner),0.36,0,12,0.94)
			if level == 0:
				for cx in [-17.0*tan(PI/8),0.0]: cylinder(Vector3(cx,base,17.0),Vector3(cx,9.45,17.0),0.27,0,10,0.92)
		if kind == 1:
			for pair in [[outer,side/2],[inner,inner*tan(PI/8)]]:
				beam(Vector3(-pair[1],top-0.5,pair[0]),Vector3(pair[1],top-0.5,pair[0]),0.45,0.62,0)
				beam(Vector3(-pair[1],top-1.22,pair[0]),Vector3(pair[1],top-1.22,pair[0]),0.27,0.32,1)
			beam(Vector3(-side/2,top-0.45,outer),Vector3(-inner*tan(PI/8),top-0.45,inner),0.45,0.65,1)
			if level == 0: beam(Vector3(-17*tan(PI/8),9.3,17),Vector3(17*tan(PI/8),9.3,17),0.35,0.45,0)
			if level > 0:
				for i in range(11):
					var x=lerpf(-side/2,side/2,i/10.0)
					beam(Vector3(x,base+0.1,outer+0.42),Vector3(x,base+1.04,outer+0.42),0.12,0.12,1)
				beam(Vector3(-side/2,base+1.04,outer+0.42),Vector3(side/2,base+1.04,outer+0.42),0.16,0.18,0)
		if kind == 2:
			var scale_value=(R.EAVE[level]-top)/1.65
			for x in xs: bracket(x,outer,top,Vector3.BACK,scale_value)
			bracket(-side/2,outer,top,Vector3(-0.383,0,0.924),scale_value)
			bracket(-inner*tan(PI/8),inner,top,Vector3.BACK,0.85)
			if level == 0:
				for x in [-17*tan(PI/8),0]: bracket(x,17,9.4,Vector3.BACK,0.7)
		if kind == 3:
			var rise=[3.6,3.8,3.4,3.0,5.8][level]
			var inside=R.outer(mini(level+1,4))-0.15 if level < 4 else 0.65
			roof(R.OUTER_ROOF[level],inside,R.EAVE[level],rise)
			if level == 0: roof(18.6,outer-0.15,10.65,3.6)
		if kind == 4:
			var y=R.DARK[level];var upper=R.BASE[level+1]
			for z in [outer,inner]:
				var half=z*tan(PI/8)
				beam(Vector3(-half,y,z),Vector3(half,y,z),0.43,0.5,0)
				beam(Vector3(-half,upper-0.25,z),Vector3(half,upper-0.25,z),0.43,0.5,1)
				for x in [-half,0.0]: cylinder(Vector3(x,y,z),Vector3(x,upper,z),0.25,0,10)
				beam(Vector3(-half,y+0.1,z),Vector3(-0.2,upper-0.35,z),0.23,0.26,1)
				beam(Vector3(0.2,upper-0.35,z),Vector3(half,y+0.1,z),0.23,0.26,1)
			beam(Vector3(-side/2,upper-0.2,outer),Vector3(-inner*tan(PI/8),upper-0.2,inner),0.35,0.42,0)
	var mesh=finish();cache[id]=mesh
	return mesh

func foundation() -> ArrayMesh:
	begin(Vector3.ZERO)
	for step in range(4):
		cylinder(Vector3(0,step*1.1,0),Vector3(0,(step+1)*1.1,0),23.4-step*0.8,4,8)
	for s in range(8):
		var angle=s*PI/4.0
		for r in [R.outer(0),R.INNER[0]]:
			var a=Vector3(-r*tan(PI/8),4.415,r).rotated(Vector3.UP,angle)
			var b=Vector3(r*tan(PI/8),4.415,r).rotated(Vector3.UP,angle)
			beam(a,b,0.035,0.035,5)
	return finish()

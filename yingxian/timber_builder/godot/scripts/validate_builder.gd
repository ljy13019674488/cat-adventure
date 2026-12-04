extends SceneTree
const Rules = preload("res://scripts/build_rules.gd")
const Geometry = preload("res://scripts/timber_mesh.gd")
var failures: Array[String] = []
var passed: int = 0
func check(value: bool,message: String) -> void:
	if value: passed+=1
	else: failures.append(message);printerr("FAIL: ",message)
func _initialize() -> void:
	var r=Rules.new()
	check(not r.place(0,1,0,0,0).is_empty(),"unsupported beam rejected")
	check(not r.place(0,0,1,0,0).is_empty(),"wrong direction rejected")
	check(not r.place(0,0,0,0,3).is_empty(),"distant drop rejected")
	check(not r.place(1,0,0,0,0).is_empty(),"upper floor locked")
	check(r.place(0,0,0,0,0).is_empty(),"first column accepted")
	check(not r.place(0,0,0,0,0).is_empty(),"duplicate rejected")
	check(r.repeat_kind(0,0).is_empty(),"repeat requires two manual placements")
	check(not r.place(0,1,0,0,0).is_empty(),"one-ended beam rejected")
	check(r.place(0,0,1,PI/4,0).is_empty(),"adjacent column accepted")
	check(r.repeat_kind(0,0).size()==6,"repeat fills other column sectors")
	check(r.undo().size()==6 and r.placed.size()==2,"undo repeats as one transaction")
	check(r.repeat_kind(0,0).size()==6,"repeat after undo")
	check(r.place(0,1,0,0,0).is_empty(),"two-ended beam accepted")
	check(not r.place(0,2,0,0,0).is_empty(),"bracket requires both adjoining connections")
	r=Rules.new()
	var geo=Geometry.new();var triangles=0
	for l in range(5):
		for k in range(Rules.kinds(l)):
			var mesh=geo.module(l,k)
			check(mesh.get_surface_count()>0,"mesh exists %d:%d"%[l,k])
			for surface in range(mesh.get_surface_count()): triangles+=mesh.surface_get_array_index_len(surface)/3
			check(r.current_level()==l,"expected active floor")
			for s in range(2): check(r.place(l,k,s,s*PI/4,0).is_empty(),"manual placement %d:%d:%d"%[l,k,s])
			check(r.repeat_kind(l,k).size()==6,"repeat completes family")
	check(r.current_level()==5 and r.placed.size()==192,"all five clear and four blind levels complete")
	check(r.place(5,5,0,0,0).is_empty(),"finial accepted")
	check(r.placed.size()==Rules.TOTAL and r.manual_count()==49,"full build counts")
	check(geo.module(5,5).get_surface_count()>0,"finial mesh")
	var saved=JSON.parse_string(JSON.stringify(r.snapshot()));var restored=Rules.new()
	check(restored.restore(saved) and restored.placed.size()==193,"JSON round trip")
	check(restored.undo().size()==1 and restored.placed.size()==192,"undo after restore")
	check(not Rules.new().restore({"version":1,"placed":{"bad":{}},"history":[["bad"]]}),"corrupt save rejected")
	check(not Rules.new().restore({"version":999}),"incompatible save rejected")
	print("BUILDER_VALIDATION ",JSON.stringify({"passed":passed,"failed":failures,"unique_module_triangles":triangles,"full_assembly_parts":193,"minimum_manual_parts":49}))
	quit(0 if failures.is_empty() else 1)

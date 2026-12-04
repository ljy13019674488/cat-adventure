extends Node3D
const Rules = preload("res://scripts/build_rules.gd")
const Geometry = preload("res://scripts/timber_mesh.gd")
const SAVE = "user://timber_builder_v1.json"
const DESCRIPTIONS = [
	"先立柱，再成网\n\n内外柱圈共同组织空间。拖出一组柱架，对准石台上的接口；转向后，让八个方向逐渐闭合。",
	"两端相接，才成为联系\n\n联枋把相邻柱头连在一起。试试把梁放在缺柱的位置：少一个支承，就还不能接合。",
	"层层叠置，逐步出挑\n\n斗承栱、栱承斗，交错铺作把支承从柱头向外延伸。转角处还要回应另一方向的屋檐。",
	"屋面由下方承托\n\n先有铺作，再有出檐。每片屋盖连接相邻支承；八面闭合，灰瓦与起翘的檐角才连成一圈。",
	"看不见的一层，也在连接\n\n明层之间藏着低矮的结构层。短柱与斜向构件把上下联系起来，为下一层建立起点。",
	"一座塔，来自许多次接合\n\n五个明层、四个暗层、首层重檐。把塔刹放到最高处，完成这次营造。"
]
const NOTES = ["柱网 · 内外相应","联枋 · 八角闭合","铺作 · 交错出挑","屋盖 · 因承而展","暗层 · 上下相联","塔刹 · 合塔"]
var rules = Rules.new()
var geo = Geometry.new()
var built = Node3D.new()
var sockets = Node3D.new()
var camera = Camera3D.new()
var pieces: Dictionary = {}
var socket_nodes: Array = []
var selected: int = 0
var rotation_step: int = 0
var drag: MeshInstance3D
var candidate: int = -1
var orbiting = false
var yaw: float = 0.38
var pitch: float = 0.56
var radius: float = 65.0
var focus = Vector3(0,9,0)
var target_focus = Vector3(0,9,0)
var target_radius: float = 65.0
var overview = false
var clock: float = 0
var debug_clock: float = 0
var active_level: int = 0
var toast_time: float = 0
var drag_mouse = Vector2.ZERO
var ui = Control.new()
var chapter: Label
var count_label: Label
var note_title: Label
var description: Label
var feedback: Label
var angle_label: Label
var repeat_button: Button
var module_row: HBoxContainer
var tray_buttons: Array[Button] = []
var complete_panel: PanelContainer
var status_label: Label
var confirm_reset: ConfirmationDialog
var saved_ok = false
var glow_good = Geometry.material(Color("58bba5"),true)
var glow_bad = Geometry.material(Color("e3b66a"),true)
var glow_hover = Geometry.material(Color("f5e3b4"),true)

func _ready() -> void:
	make_world(); make_ui(); load_progress(); rebuild()
	set_feedback("从下方拖出柱架，放到石台上的绿色接口。",false)
	if rules.placed.size()>0: set_feedback("已恢复上次营造进度。",false)
	if rules.placed.size()==Rules.TOTAL: pitch=0.34;show_complete()

func make_world() -> void:
	var env=WorldEnvironment.new();var e=Environment.new()
	e.background_mode=Environment.BG_COLOR;e.background_color=Color("c9d0c4")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("ebecd9");e.ambient_light_energy=0.35
	e.tonemap_mode=Environment.TONE_MAPPER_LINEAR;env.environment=e;add_child(env)
	var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-42,-32,0);sun.light_color=Color("fff0d2");sun.light_energy=0.95;sun.shadow_enabled=true;sun.directional_shadow_max_distance=180;add_child(sun)
	var fill=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-20,130,0);fill.light_color=Color("c6d9e0");fill.light_energy=0.22;add_child(fill)
	var ground=MeshInstance3D.new();var plane=PlaneMesh.new();plane.size=Vector2(2000,2000);ground.mesh=plane;ground.material_override=Geometry.material(Color("848e78"));ground.position.y=-0.05;add_child(ground)
	var base=MeshInstance3D.new();base.mesh=geo.foundation();add_child(base)
	add_child(built);add_child(sockets);add_child(camera);camera.current=true;camera.fov=43;camera.far=500;camera.near=0.2
	for i in range(8):
		var label=Label3D.new();label.text="%02d"%(i+1);label.font=load("res://assets/fonts/PagodaUI.ttf");label.font_size=64;label.pixel_size=0.014;label.modulate=Color("5a6457");label.outline_size=0
		label.position=Vector3(0,4.42,19.8).rotated(Vector3.UP,i*PI/4);label.rotation=Vector3(-PI/2,i*PI/4,0);add_child(label)

func style(bg: Color,border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s=StyleBoxFlat.new();s.bg_color=bg;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(8);s.content_margin_left=16;s.content_margin_right=16;s.content_margin_top=12;s.content_margin_bottom=12;return s

func label_text(value: String,size_value: int,color: Color = Color("e9e7d9")) -> Label:
	var l=Label.new();l.text=value;l.add_theme_font_size_override("font_size",size_value);l.add_theme_color_override("font_color",color);l.mouse_filter=Control.MOUSE_FILTER_IGNORE;return l

func button_text(value: String,action: Callable) -> Button:
	var b=Button.new();b.text=value;b.custom_minimum_size=Vector2(0,42);b.focus_mode=Control.FOCUS_NONE;b.add_theme_stylebox_override("normal",style(Color("354b42"),Color("69796b")));b.add_theme_stylebox_override("hover",style(Color("476451"),Color("abbd9d")));b.add_theme_stylebox_override("pressed",style(Color("667b55")));b.pressed.connect(action);return b

func make_ui() -> void:
	var layer=CanvasLayer.new();add_child(layer);layer.add_child(ui);ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var theme=Theme.new();theme.default_font=load("res://assets/fonts/PagodaUI.ttf");theme.default_font_size=17;ui.theme=theme
	var brand=VBoxContainer.new();brand.position=Vector2(32,24);ui.add_child(brand)
	brand.add_child(label_text("YINGXIAN  /  TIMBER ATELIER",12,Color("405b4f")))
	brand.add_child(label_text("应县木塔 · 营造积木",28,Color("243d32")))
	var top=HBoxContainer.new();ui.add_child(top);top.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT);top.offset_left=-530;top.offset_right=-28;top.offset_top=28;top.offset_bottom=72;top.add_theme_constant_override("separation",8)
	top.add_child(button_text("Z 撤销",undo));top.add_child(button_text("全塔 / 当前层",toggle_view));top.add_child(button_text("重新营造",request_reset))
	var side=PanelContainer.new();ui.add_child(side);side.position=Vector2(28,121);side.size=Vector2(276,464);side.add_theme_stylebox_override("panel",style(Color("203c32f5")))
	var v=VBoxContainer.new();v.add_theme_constant_override("separation",15);side.add_child(v)
	chapter=label_text("第一明层",24);v.add_child(chapter)
	count_label=label_text("",13,Color("acbca9"));v.add_child(count_label)
	v.add_child(HSeparator.new());note_title=label_text("",20,Color("e4c58c"));v.add_child(note_title)
	description=label_text("",17,Color("ccd5c6"));description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;description.custom_minimum_size=Vector2(240,220);v.add_child(description)
	angle_label=label_text("",15,Color("e4c58c"));v.add_child(angle_label)
	var rotate_row=HBoxContainer.new();v.add_child(rotate_row);rotate_row.add_theme_constant_override("separation",8)
	rotate_row.add_child(button_text("Q 逆转 45°",func(): rotate_part(-1)));rotate_row.add_child(button_text("E 顺转 45°",func(): rotate_part(1)))
	var support=label_text("组合件用于理解支承关系\n不等同于实际施工或榫卯复原",12,Color("7f9481"));v.add_child(support)
	var bottom=PanelContainer.new();ui.add_child(bottom);bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);bottom.offset_left=28;bottom.offset_right=-28;bottom.offset_top=-184;bottom.offset_bottom=-24;bottom.add_theme_stylebox_override("panel",style(Color("1d362df5")))
	var bv=VBoxContainer.new();bottom.add_child(bv);bv.add_theme_constant_override("separation",8)
	var line=HBoxContainer.new();bv.add_child(line)
	feedback=label_text("",17,Color("e9d3a6"));feedback.size_flags_horizontal=Control.SIZE_EXPAND_FILL;feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;line.add_child(feedback)
	repeat_button=button_text("同制复用",repeat_current);line.add_child(repeat_button)
	module_row=HBoxContainer.new();module_row.add_theme_constant_override("separation",10);bv.add_child(module_row)
	status_label=label_text("左键拖出构件 → 对准接口松手   ·   Q / E 转向   ·   右键拖动环绕   ·   滚轮缩放",13,Color("a8bda9"));bv.add_child(status_label)
	confirm_reset=ConfirmationDialog.new();confirm_reset.title="重新营造";confirm_reset.dialog_text="清空这次拼装，从柱网重新开始？";confirm_reset.ok_button_text="重新开始";confirm_reset.cancel_button_text="继续营造";confirm_reset.confirmed.connect(reset_game);ui.add_child(confirm_reset)
	complete_panel=PanelContainer.new();ui.add_child(complete_panel);complete_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER);complete_panel.offset_left=-230;complete_panel.offset_right=230;complete_panel.offset_top=-160;complete_panel.offset_bottom=160;complete_panel.add_theme_stylebox_override("panel",style(Color("203c32"),Color("bfa476")));complete_panel.hide()

func refresh_ui() -> void:
	var l=rules.current_level();active_level=l
	chapter.text="合塔 · 安放塔刹" if l==5 else "第%s明层  /  %02d"%[["一","二","三","四","五"][l],l+1]
	count_label.text="已接合 %d / %d   ·   亲手拼装 %d"%[rules.placed.size(),Rules.TOTAL,rules.manual_count()]
	if l==5: selected=5
	elif selected>=Rules.kinds(l): selected=0
	note_title.text=NOTES[selected];description.text=DESCRIPTIONS[selected]
	angle_label.text="当前榫向   %03d°"%(rotation_step*45)
	for child in module_row.get_children(): child.queue_free()
	tray_buttons.clear()
	var available=[5] if l==5 else range(Rules.kinds(l))
	for k in available:
		var n=rules.count_kind(l,k);var total=1 if k==5 else 8
		var b=Button.new();b.text="%02d   %s    %d / %d\n%s"%[k+1,Rules.KINDS[k],n,total,"按住拖出" if n<total else "已闭合"]
		b.custom_minimum_size=Vector2(0,62);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.focus_mode=Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal",style(Color("6b7959") if k==selected else Color("344e40"),Color("d5bc89") if k==selected else Color("607665")))
		b.add_theme_stylebox_override("hover",style(Color("627d5c"),Color("d5bc89")));b.gui_input.connect(func(event): tray_input(event,k));module_row.add_child(b);tray_buttons.append(b)
	var count=rules.manual_count(l,selected)
	repeat_button.disabled=count<2 or selected==5 or rules.count_kind(l,selected)==8
	repeat_button.text="同制复用 · 补齐本圈" if count>=2 else "手装 %d / 2 后可复用"%count
	if selected==5: repeat_button.text="营造完成" if rules.placed.size()==Rules.TOTAL else "最后一件 · 塔刹"

func rebuild() -> void:
	cancel_drag()
	for child in built.get_children(): built.remove_child(child);child.queue_free()
	pieces.clear()
	for id in rules.placed: add_piece(id,false)
	refresh_ui();make_sockets();update_focus()

func add_piece(id: String,animate: bool = true) -> void:
	var p=rules.placed[id];var node=MeshInstance3D.new();node.mesh=geo.module(p.level,p.kind);node.position=Rules.pivot(p.level,p.kind,p.sector);node.rotation.y=p.sector*PI/4;built.add_child(node);pieces[id]=node
	if animate:
		node.position.y+=0.65;create_tween().tween_property(node,"position:y",Rules.height(p.level,p.kind),0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func make_sockets() -> void:
	for child in sockets.get_children(): sockets.remove_child(child);child.queue_free()
	socket_nodes.clear()
	var l=rules.current_level()
	if rules.placed.size()==Rules.TOTAL: return
	for s in range(1 if selected==5 else 8):
		if rules.has_part(l,selected,s): continue
		var n=Node3D.new();n.position=Rules.pivot(l,selected,s);n.rotation.y=s*PI/4;sockets.add_child(n)
		var m=MeshInstance3D.new();var ring=TorusMesh.new();ring.inner_radius=0.57;ring.outer_radius=0.76;ring.rings=24;ring.ring_segments=8;m.mesh=ring;n.add_child(m)
		m.material_override=glow_good if rules.support_reason(l,selected,s).is_empty() else glow_bad
		var arrow=MeshInstance3D.new();var box_mesh=BoxMesh.new();box_mesh.size=Vector3(0.17,0.10,1.05);arrow.mesh=box_mesh;arrow.position.z=0.78;arrow.material_override=m.material_override;n.add_child(arrow)
		var tag=Label3D.new();tag.font=load("res://assets/fonts/PagodaUI.ttf");tag.font_size=44;tag.text="%02d · %d°"%[s+1,s*45];tag.pixel_size=0.020;tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;tag.position=Vector3(0,0.8,0);tag.modulate=Color("244b41");tag.outline_modulate=Color("e5ead8");tag.outline_size=8;n.add_child(tag)
		socket_nodes.append({"node":n,"sector":s,"mesh":m})

func tray_input(event: InputEvent,kind: int) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if rules.placed.size()==Rules.TOTAL: return
		selected=kind;refresh_ui();make_sockets();update_focus();start_drag(get_viewport().get_mouse_position())

func start_drag(mouse: Vector2) -> void:
	cancel_drag()
	if rules.count_kind(rules.current_level(),selected)>=(1 if selected==5 else 8): set_feedback("这一圈已完成，可以换下一类构件。",false);return
	drag=MeshInstance3D.new();drag.mesh=geo.module(rules.current_level(),selected);drag.rotation.y=rotation_step*PI/4;add_child(drag)
	move_drag(mouse)

func cancel_drag() -> void:
	if is_instance_valid(drag): drag.queue_free()
	drag=null;candidate=-1

func move_drag(mouse: Vector2) -> void:
	if not is_instance_valid(drag): return
	drag_mouse=mouse
	var l=rules.current_level();var plane=Plane(Vector3.UP,Rules.height(l,selected))
	var point=plane.intersects_ray(camera.project_ray_origin(mouse),camera.project_ray_normal(mouse))
	if point==null: return
	var closest=2.4;candidate=-1
	for entry in socket_nodes:
		var d=Vector2(point.x-entry.node.position.x,point.z-entry.node.position.z).length()
		if d<closest: closest=d;candidate=entry.sector
	drag.position=point;drag.rotation.y=rotation_step*PI/4
	if candidate>=0:
		drag.position=Rules.pivot(l,selected,candidate)
		var reason=rules.check(l,selected,candidate,drag.rotation.y,0)
		set_feedback("接口对齐 · 松手接合" if reason.is_empty() else reason,not reason.is_empty())
	else: set_feedback("拖向接口 · Q / E 转向 · 右键环绕可看背面",false)
	for entry in socket_nodes:
		entry.mesh.material_override=glow_hover if entry.sector==candidate else (glow_good if rules.support_reason(l,selected,entry.sector).is_empty() else glow_bad)

func finish_drag() -> void:
	if not is_instance_valid(drag): return
	var l=rules.current_level();var s=candidate
	if s<0: set_feedback("还没接近接口。可以先用 Q / E 转好方向，再拖一次。",true);cancel_drag();return
	var reason=rules.place(l,selected,s,rotation_step*PI/4,0)
	cancel_drag()
	if not reason.is_empty(): set_feedback(reason,true);return
	add_piece(Rules.key(l,selected,s));set_feedback("%s接合 · %s"%[Rules.KINDS[selected],NOTES[selected]],false)
	after_placement(l)

func after_placement(old_level: int) -> void:
	save_progress()
	if rules.current_level()!=old_level:
		selected=0;rotation_step=0;overview=false
		set_feedback("这一层闭合了。下一层向内收分，继续沿着同一套关系生长。",false)
	refresh_ui();make_sockets();update_focus()
	if rules.placed.size()==Rules.TOTAL: pitch=0.34;show_complete()

func rotate_part(direction: int) -> void:
	rotation_step=posmod(rotation_step+direction,8);angle_label.text="当前榫向   %03d°"%(rotation_step*45)
	if is_instance_valid(drag): move_drag(drag_mouse)

func repeat_current() -> void:
	cancel_drag();var l=rules.current_level();var added=rules.repeat_kind(l,selected)
	if added.is_empty(): set_feedback("还没有满足支承关系的空接口。先完成下方连接。",true);return
	for id in added: add_piece(id)
	set_feedback("同制复用 · 已接合 %d 件；相同规则，环绕成塔。"%added.size(),false);after_placement(l)

func undo() -> void:
	cancel_drag();complete_panel.hide();var ids=rules.undo()
	if ids.is_empty(): set_feedback("还没有可撤销的拼接。",false);return
	selected=0;overview=false;rebuild();save_progress();set_feedback("已撤回上一次拼接。",false)

func request_reset() -> void:
	cancel_drag();confirm_reset.popup_centered(Vector2i(410,160))

func reset_game() -> void:
	rules=Rules.new();selected=0;rotation_step=0;overview=false;complete_panel.hide();rebuild();save_progress();set_feedback("重新放样：从内外两圈柱架开始。",false)

func toggle_view() -> void:
	overview=not overview;update_focus()

func update_focus() -> void:
	var l=rules.current_level()
	if overview or rules.placed.size()==Rules.TOTAL:
		target_focus=Vector3(0,34,0);target_radius=150
	else:
		var y=64.0 if l==5 else (Rules.BASE[l]+Rules.EAVE[l])*0.5
		target_focus=Vector3(0,y,0);target_radius=65 if l==0 else 58

func set_feedback(value: String,error: bool) -> void:
	feedback.text=value;feedback.add_theme_color_override("font_color",Color("f1bc83") if error else Color("e9d3a6"));toast_time=7

func save_progress() -> void:
	var file=FileAccess.open(SAVE,FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(rules.snapshot()));saved_ok=true
	else: saved_ok=false

func load_progress() -> void:
	if not FileAccess.file_exists(SAVE): return
	var data=JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if data is Dictionary: saved_ok=rules.restore(data)

func show_complete() -> void:
	for child in complete_panel.get_children(): child.queue_free()
	var v=VBoxContainer.new();v.add_theme_constant_override("separation",18);complete_panel.add_child(v)
	v.add_child(label_text("合塔 · 营造完成",28,Color("ebcf95")))
	v.add_child(label_text("193 次接合，成就一座塔。",20))
	v.add_child(label_text("亲手拼装 %d 件  ·  同制复用 %d 件\n五明四暗，六重檐影。"%[rules.manual_count(),rules.placed.size()-rules.manual_count()],17,Color("bdcdb7")))
	v.add_child(button_text("环绕欣赏我的木塔",func(): complete_panel.hide()))
	v.add_child(button_text("再营造一次",request_reset));complete_panel.show()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_Q: rotate_part(-1)
		elif event.keycode==KEY_E: rotate_part(1)
		elif event.keycode==KEY_Z: undo()
		elif event.keycode==KEY_ESCAPE: cancel_drag()
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed: finish_drag()
		if event.button_index==MOUSE_BUTTON_RIGHT: orbiting=event.pressed
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP: target_radius=clampf(target_radius*0.91,23,160)
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN: target_radius=clampf(target_radius*1.10,23,160)
	if event is InputEventMouseMotion:
		if orbiting: yaw-=event.relative.x*0.006;pitch=clampf(pitch+event.relative.y*0.004,0.15,1.22)
		if is_instance_valid(drag): move_drag(event.position)

func _process(delta: float) -> void:
	clock+=delta;focus=focus.lerp(target_focus,1-exp(-delta*6));radius=lerpf(radius,target_radius,1-exp(-delta*6))
	camera.position=focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*radius
	camera.look_at(focus);camera.h_offset=-3.5
	for entry in socket_nodes: entry.mesh.scale=Vector3.ONE*(1.0+0.065*sin(clock*2.8+entry.sector))
	debug_clock+=delta
	if debug_clock>0.35: debug_clock=0;diagnostics()

func diagnostics() -> void:
	if not OS.has_feature("web"): return
	var targets: Array=[]
	for entry in socket_nodes:
		var p=camera.unproject_position(entry.node.global_position)
		targets.append({"sector":entry.sector,"x":snappedf(p.x,0.1),"y":snappedf(p.y,0.1),"angle":entry.sector*45,"ready":rules.support_reason(active_level,selected,entry.sector).is_empty()})
	var trays: Array=[]
	for b in tray_buttons:
		var rect=b.get_global_rect();trays.append({"text":b.text,"x":rect.get_center().x,"y":rect.get_center().y})
	var data={"ready":true,"level":active_level,"selected":selected,"angle":rotation_step*45,"placed":rules.placed.size(),"total":Rules.TOTAL,"manual":rules.manual_count(),"complete":rules.placed.size()==Rules.TOTAL,"dragging":is_instance_valid(drag),"candidate":candidate,"feedback":feedback.text,"targets":targets,"trays":trays,"saved":saved_ok,"fps":Engine.get_frames_per_second(),"viewport":[get_viewport().get_visible_rect().size.x,get_viewport().get_visible_rect().size.y]}
	JavaScriptBridge.eval("document.body.dataset.builderState="+JSON.stringify(JSON.stringify(data))+";",true)

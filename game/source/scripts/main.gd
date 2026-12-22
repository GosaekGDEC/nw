extends Node
## NEURAL WORKS — open module workbench with a guided tutorial manual.

var state := "title"
var wb: Workbench
var manual: ManualPanel
var topbar: TopBar
var partsbar: PartsBar
var title: TitleScreen


func _ready() -> void:
	wb = Workbench.new()
	wb.position = Vector2(352, 56)
	wb.size = Vector2(928, 590)
	add_child(wb)
	wb.status_changed.connect(_on_status)
	wb.chapter_completed.connect(_on_chapter_completed)

	manual = ManualPanel.new()
	manual.wb = wb
	manual.position = Vector2(16, 64)
	manual.size = Vector2(328, 648)
	add_child(manual)
	manual.chapter_selected.connect(_on_chapter_selected)
	manual.next_pressed.connect(_on_next_chapter)

	topbar = TopBar.new()
	topbar.position = Vector2.ZERO
	topbar.size = Vector2(1280, 56)
	add_child(topbar)
	topbar.run_pressed.connect(_on_run)
	topbar.clear_pressed.connect(_on_clear)
	topbar.mute_pressed.connect(_on_mute)

	partsbar = PartsBar.new()
	partsbar.position = Vector2(352, 646)
	partsbar.size = Vector2(928, 74)
	add_child(partsbar)
	partsbar.part_pressed.connect(_on_part)

	title = TitleScreen.new()
	add_child(title)
	title.start_pressed.connect(_start_game)

	_show_title()

	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and ResourceLoader.exists("res://tests/devtools.gd"):
		var scr = load("res://tests/devtools.gd")
		if scr != null:
			var dev = scr.new()
			dev.main = self
			add_child(dev)
			if "--autoshot" in args:
				dev.call_deferred("run_shots")
			elif "--flowtest" in args or "--clicktest" in args:
				dev.call_deferred("run_flowtest")


func _show_title() -> void:
	state = "title"
	title.show_title()
	topbar.set_muted(Sfx.muted)


func _start_game() -> void:
	if state == "bench":
		return
	state = "bench"
	title.visible = false
	Sfx.play("start", -5)
	topbar.set_muted(Sfx.muted)
	manual.reset_hint()
	wb._on_edited()


# ---------------------------------------------------------------- signals

func _on_status(text: String, kind: String) -> void:
	topbar.set_status(text, kind)


func _on_chapter_completed(_idx: int) -> void:
	manual.queue_redraw()


func _on_chapter_selected(idx: int) -> void:
	wb.set_chapter(idx)


func _on_next_chapter() -> void:
	if wb.chapter_index < wb.chapters.size() - 1:
		wb.set_chapter(wb.chapter_index + 1)


func _on_run() -> void:
	if state == "bench":
		wb.run_tests()


func _on_clear() -> void:
	if state == "bench":
		wb.clear_bench()


func _on_mute() -> void:
	var m := Sfx.toggle_mute()
	topbar.set_muted(m)
	if not m:
		Sfx.play("click", -8)


func _on_part(type: String) -> void:
	if state == "bench":
		wb.add_module(type)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key == 0:
		key = event.physical_keycode
	if key == KEY_M:
		_on_mute()
		return
	if state == "title":
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			_start_game()
		return
	if state != "bench":
		return
	match key:
		KEY_R:
			wb.run_tests()
		KEY_F:
			wb.fit_view()
		KEY_DELETE, KEY_BACKSPACE:
			wb.delete_selected()
		KEY_ESCAPE:
			wb.clear_selection()


# ---------------------------------------------------------------- screenshot helper (dev)

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://.shots")
	img.save_png(dir.path_join(file_name))
	print("SHOT ", file_name)

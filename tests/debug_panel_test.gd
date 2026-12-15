extends SceneTree
## 디버그 튜닝 패널 자동 테스트.
## 실행: Godot --headless --path . -s res://tests/debug_panel_test.gd

const TEST_SAVE := "user://tuning_test.tres"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		_failures += 1
		print("  FAIL ", what)


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var tuning: GameTuning = main.tuning
	var panel: DebugPanel = main._debug_panel
	panel.save_path = TEST_SAVE
	var rows: Dictionary = panel._rows

	print("[rows]")
	_check(rows.has("fire_rate") and rows.has("enemy_speed_mult") and rows.has("crate_hits"), "range rows are generated")
	_check(rows.has("wave_sizes") and rows.wave_sizes.has("edit"), "wave_sizes gets a text field")
	_check(not rows.has("field_width"), "field_width is read-only (no editable row)")

	print("[groups]")
	panel.visible = true
	_check(panel._groups.has("Player") and panel._groups.has("Weapon (pistol)"), "groups are created from @export_group")
	_check(not panel._groups.has("Resource"), "built-in Resource group is skipped")
	_check(not panel.is_group_open("Weapon (pistol)"), "groups start collapsed")
	await process_frame
	await process_frame
	var collapsed_h := panel.size.y
	(panel._groups["Weapon (pistol)"].button as Button).pressed.emit()
	await process_frame
	await process_frame
	_check(panel.is_group_open("Weapon (pistol)"), "clicking a header expands it")
	_check(collapsed_h < 720.0, "collapsed panel is shorter than the screen (%.0f px)" % collapsed_h)
	_check(panel.size.y > collapsed_h + 100.0, "panel grows when a group opens (%.0f -> %.0f px)" % [collapsed_h, panel.size.y])
	for g: String in panel._groups:
		panel.set_group_open(g, true)
	await process_frame
	await process_frame
	_check(panel.size.y <= 1280.0 + 0.5, "fully expanded panel fits the screen (%.0f px)" % panel.size.y)
	for g: String in panel._groups:
		panel.set_group_open(g, g == "Weapon (pistol)")
	await process_frame
	_check(rows.fire_rate.slider.is_visible_in_tree(), "rows of an open group are visible")
	_check(not rows.move_speed.slider.is_visible_in_tree(), "rows of a closed group are hidden")
	(panel._groups["Weapon (pistol)"].button as Button).pressed.emit()
	_check(not panel.is_group_open("Weapon (pistol)"), "clicking again collapses it")
	panel.visible = false

	print("[hud layout]")
	_check(not panel.visible, "panel starts closed")
	main._toggle_debug_panel()
	main._update_hud()
	var lines: PackedStringArray = (main.stats_label as Label).text.split("\n")
	_check(lines.size() >= 6, "HUD switches to the narrow layout when the panel opens")
	_check((main.stats_label as Label).offset_right <= 720.0 - DebugPanel.PANEL_WIDTH, "HUD stays left of the panel")
	main._toggle_debug_panel()
	main._update_hud()
	_check((main.stats_label as Label).text.split("\n").size() == 4, "HUD goes back to the wide layout when closed")

	print("[slider / spinbox]")
	rows.fire_rate.slider.value = 12.0
	_check(is_equal_approx(tuning.fire_rate, 12.0), "slider sets fire_rate")
	_check(is_equal_approx(rows.fire_rate.spin.value, 12.0), "slider updates spinbox")
	rows.fire_rate.spin.value = 7.5
	_check(is_equal_approx(tuning.fire_rate, 7.5), "spinbox sets fire_rate")
	_check(is_equal_approx(rows.fire_rate.slider.value, 7.5), "spinbox updates slider")
	rows.base_hp.spin.value = 33.0
	_check(tuning.base_hp == 33 and typeof(tuning.base_hp) == TYPE_INT, "int value stays int")
	_check(panel._is_changed("fire_rate") and not panel._is_changed("move_speed"), "changed values are detected")
	_check((panel._groups["Weapon (pistol)"].button as Button).text.contains("(1 changed)"), "collapsed group header shows changed count")
	_check(not (panel._groups["Player"].button as Button).text.contains("changed") \
			or (panel._groups["Player"].button as Button).text.contains("(1 changed)"), "other group headers are unaffected")

	print("[wave_sizes]")
	panel._set_array("wave_sizes", "10, 20, x, 30")
	_check(tuning.wave_sizes == PackedInt32Array([10, 20, 30]), "comma list is parsed, junk skipped")
	panel._set_array("wave_sizes", "abc")
	_check(tuning.wave_sizes == PackedInt32Array([10, 20, 30]), "invalid input keeps previous value")

	print("[save / load / defaults]")
	panel._save()
	_check(FileAccess.file_exists(TEST_SAVE), "save writes a file")
	panel._reset_defaults()
	_check(is_equal_approx(tuning.fire_rate, 6.0) and tuning.base_hp == 20, "defaults restore values")
	_check(tuning.wave_sizes == PackedInt32Array([60, 100, 150]), "defaults restore wave_sizes")
	_check(is_equal_approx(rows.fire_rate.slider.value, 6.0), "defaults refresh the UI")
	panel._load()
	_check(is_equal_approx(tuning.fire_rate, 7.5) and tuning.base_hp == 33, "load restores saved values")
	_check(tuning.wave_sizes == PackedInt32Array([10, 20, 30]), "load restores wave_sizes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("[live effect]")
	panel._reset_defaults()
	main._start_game()
	main._debug_paused = true
	var before: float = main.enemies.zs[0] if main.enemies.count > 0 else 0.0
	for i in 10:
		await process_frame
	_check(main.enemies.count == 0 or is_equal_approx(main.enemies.zs[0], before), "pause stops the simulation")
	main._debug_paused = false
	main.enemies.clear()
	main.enemies.spawn(EnemyTypes.JELLY, 0.0, -20.0)
	rows.enemy_speed_mult.slider.value = 2.0
	main.enemies.advance(1.0, 0.0, 0.0, tuning.enemy_speed_mult)
	_check(is_equal_approx(main.enemies.zs[0], -16.0), "enemy_speed_mult doubles advance speed")
	rows.enemy_hp_mult.slider.value = 3.0
	main._spawn_burst(1)
	_check(is_equal_approx(main.enemies.hps[main.enemies.count - 1], 3.0), "enemy_hp_mult applies to new spawns")

	print("RESULT: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(1 if _failures > 0 else 0)

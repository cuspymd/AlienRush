extends SceneTree
## 스테이지 진행, 칼로리 게이지, 처치 숫자, 탄환 궤적 자동 테스트.
## 실행: Godot --headless --path . -s res://tests/stage_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		_failures += 1
		print("  FAIL ", what)


## 현재 웨이브를 끝낸 것으로 만들고 한 프레임 진행
func _finish_wave(main: Node) -> void:
	main.to_spawn = 0
	main.enemies.clear()
	await process_frame


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var tuning: GameTuning = main.tuning

	print("[stage table]")
	_check(StageTable.STAGES.size() == StageTable.COUNT and StageTable.COUNT == 10, "10 stages")
	var ok_growth := true
	var prev_total := 0
	var prev_speed := 0.0
	for i in StageTable.COUNT:
		var st: Dictionary = StageTable.get_stage(i)
		var total := 0
		for w: int in st.waves:
			total += w
		if float(st.speed) < prev_speed:
			ok_growth = false
		prev_total = total
		prev_speed = st.speed
		print("       stage %d: %d enemies, %d waves, speed x%.2f" % [i + 1, total, (st.waves as Array).size(), st.speed])
	_check(ok_growth, "speed never drops stage by stage")
	var first_total := 0
	for w: int in StageTable.get_stage(0).waves:
		first_total += w
	_check(prev_total > first_total, "stage 10 has more enemies than stage 1")
	_check((StageTable.get_stage(0).mix as Dictionary).keys() == ["jelly"], "stage 1 mixes jelly only")
	var names_ok := true
	var all_differ := true
	var prev_patterns: Array = []
	for i in StageTable.COUNT:
		var pats: Array = (StageTable.get_stage(i).patterns as Dictionary).keys()
		pats.sort()
		for pn: String in pats:
			if not StageTable.PATTERNS.has(pn):
				names_ok = false
		for kn: String in StageTable.get_stage(i).mix:
			if not EnemyTypes.BY_NAME.has(kn):
				names_ok = false
		if pats == prev_patterns:
			all_differ = false
		prev_patterns = pats
	_check(names_ok, "stage tables only use known patterns and enemy names")
	_check(all_differ, "each stage uses a different pattern set than the one before")

	print("[stage flow]")
	_check(main.stage_index == 0 and main.state == main.State.WAVE_BREAK and main.wave_index == -1, "game starts on the stage 1 banner")
	main._update_hud()
	_check((main.center_label as Label).text.contains("STAGE 1"), "banner shows STAGE 1")
	main._break_timer = 0.0
	await process_frame
	_check(main.state == main.State.PLAYING and main.wave_index == 0, "banner leads into wave 1")
	_check(main.to_spawn > 0 and main.to_spawn <= 60, "wave 1 size comes from the stage table")
	var waves: int = main._wave_count()
	for w in waves:
		await _finish_wave(main)
		if main.state == main.State.WAVE_BREAK:
			main._break_timer = 0.0
			await process_frame
	_check(main.state == main.State.STAGE_CLEAR, "last wave cleared -> STAGE_CLEAR")
	main._update_hud()
	_check((main.center_label as Label).text.contains("CLEAR"), "clear banner is shown")
	main.weapon = Weapons.LASER
	main.weapon_level = 3
	main.hp = 3
	main._break_timer = 0.0
	await process_frame
	_check(main.stage_index == 1 and main.wave_index == -1, "stage 2 starts after the clear banner")
	_check(main.hp == tuning.base_hp, "kcal gauge resets per stage")
	_check(main.weapon == Weapons.SPREAD and main.weapon_level == 1 and main.knife_level == 0, "weapons reset at every stage start")

	print("[game over -> retry]")
	main._break_timer = 0.0
	await process_frame
	main.weapon = Weapons.HOMING
	main.weapon_level = 5
	main._damage_line(999, 0.0, 0.0)
	_check(main.state == main.State.GAME_OVER, "full gauge -> GAME_OVER")
	main._restart_after_end()
	_check(main.stage_index == 1 and main.hp == tuning.base_hp, "retry restarts the same stage")
	_check(main.weapon == Weapons.SPREAD and main.weapon_level == 1, "retry starts from SPREAD Lv1")

	print("[victory]")
	main._begin_stage(StageTable.COUNT - 1)
	main._break_timer = 0.0
	await process_frame
	for w in main._wave_count():
		await _finish_wave(main)
		if main.state == main.State.WAVE_BREAK:
			main._break_timer = 0.0
			await process_frame
	_check(main.state == main.State.VICTORY, "clearing stage 10 -> VICTORY")
	tuning.start_stage = 3
	main._restart_after_end()
	_check(main.stage_index == 2, "new game after victory starts at start_stage")
	_check(main.weapon == Weapons.SPREAD and main.weapon_level == 1, "new game starts with SPREAD Lv1")
	tuning.start_stage = 1

	print("[stage parameters]")
	main._begin_stage(9)
	_check(is_equal_approx(tuning.enemy_speed_mult, 2.0), "default enemy speed is x2.0")
	_check(is_equal_approx(main._speed_mult(), 2.0 * 1.25), "stage 10 speed multiplier stacks on the default")
	tuning.enemy_speed_mult = 2.0
	_check(is_equal_approx(main._speed_mult(), 2.5), "global enemy_speed_mult stacks on stage speed")
	tuning.enemy_speed_mult = 2.0
	main._begin_stage(0)
	var ramp: Array[float] = []
	for i in 5:
		main.wave_index = i
		ramp.append(main._speed_mult())
	_check(is_equal_approx(ramp[0], 2.0) and is_equal_approx(ramp[1], 2.0), "waves 1-2 keep the base speed")
	_check(ramp[2] > ramp[1] and ramp[3] > ramp[2], "speed steps up from wave 3")
	_check(is_equal_approx(ramp[4], tuning.final_speed_mult), "wave 5 reaches x%.1f" % tuning.final_speed_mult)
	main._begin_stage(6)
	main.wave_index = main._wave_count() - 1
	_check(is_equal_approx(main._wave_speed_mult(main.wave_index), tuning.final_speed_mult), "6-wave stages also end at the final speed")
	main._begin_stage(9)
	tuning.wave_size_mult = 0.5
	_check(main._wave_size(0) == 55, "wave_size_mult scales wave size (110 -> 55)")
	tuning.wave_size_mult = 1.0
	tuning.crate_count_add = 2
	main._begin_stage(0)
	_check(main._crate_thresholds.size() == int(StageTable.get_stage(0).crates) + 2, "crate_count_add adds crates (+2)")
	tuning.crate_count_add = 0

	print("[kcal gauge]")
	main._begin_stage(0)
	main._damage_line(5, 0.0, 1.0)
	main._update_hud()
	var gauge: KcalGauge = main._gauge
	_check(gauge.eaten == 5 and gauge.max_value == 20, "gauge shows eaten kcal (5 / 20)")
	_check(gauge._bump > 0.0, "damage bumps the gauge")
	_check(gauge.fill_color(0.0).g > gauge.fill_color(1.0).g, "gauge turns from green to red")

	print("[kill popups]")
	main._begin_stage(0)
	main._break_timer = 0.0
	await process_frame
	main.enemies.clear()
	main.to_spawn = 0
	main.enemies.spawn(EnemyTypes.PIZZA, 0.0, -5.0)
	main.enemies.hps[0] = 0.5
	main.bullets.clear()
	main.bullets.spawn(BulletPool.FORK, 0.0, -4.0, 0.0, -30.0, 1.0, 0, 0.3)
	main.bullets.advance(0.1, -40.0)
	main._resolve_bullet_hits()
	_check(main.kills == 1 and main.kcal_blocked == 800, "pizza kill adds 800 kcal blocked")
	main._popups.update(0.01)
	_check(main._popups.active >= 1, "kill spawns a floating number")
	for i in 100:
		main._popups.spawn(0.0, 0.0, "x", Color.WHITE)
	main._popups.update(0.01)
	_check(main._popups.active <= KcalPopups.CAPACITY, "popup pool never grows past capacity")
	main._popups.update(1.0)
	_check(main._popups.active == 0, "popups fade out")
	_check(main._fmt_int(1234567) == "1,234,567" and main._fmt_int(80) == "80", "kcal numbers get thousands separators")

	print("[bullet trails]")
	main.bullets.clear()
	main.bullets.spawn(BulletPool.FORK, 1.0, -0.6, 0.0, -30.0, 1.0, 0, 0.3)
	main.bullets.advance(0.5, -40.0)
	main.bullets.render()
	var tbuf: PackedFloat32Array = main.bullets._trail_buffer
	_check(main.bullets._trail_mm.visible_instance_count == 1, "one trail per bullet")
	_check(is_equal_approx(main.bullets.trail_length(0), BulletPool.TRAIL_LENGTH), "trail length is capped")
	_check(is_equal_approx(tbuf[3], 1.0) and tbuf[11] > main.bullets.zs[0], "trail sits behind the bullet")
	main.bullets.clear()
	main.bullets.spawn(BulletPool.FORK, 0.0, 0.0, 3.0, -4.0, 1.0, 0, 0.3)
	main.bullets.advance(0.1, -40.0)
	main.bullets.render()
	_check(tbuf[3] < main.bullets.xs[0] and tbuf[11] > main.bullets.zs[0], "angled trail points back along the path")

	print("[hot dogs]")
	main._begin_stage(0)
	main._break_timer = 0.0
	await process_frame
	main.enemies.clear()
	main._hotdog_timer = 0.0
	main._update_hotdogs(0.016)
	main._update_hotdogs(0.016)
	var dog := -1
	for e in main.enemies.count:
		if main.enemies.types[e] == EnemyTypes.HOTDOG:
			dog = e
	_check(dog >= 0, "stage 1 already sends hot dogs")
	var z0: float = main.enemies.zs[dog]
	main.enemies.advance(0.3, 2.5)
	_check(is_equal_approx(main.enemies.zs[dog], z0), "hot dog waits during its wind-up")
	main.enemies.advance(0.5, 2.5)
	main.enemies.advance(1.0, 2.5)
	_check(main.enemies.zs[dog] - z0 >= 10.0, "then charges fast (%.1f m in 1 s)" % (main.enemies.zs[dog] - z0))

	print("[hot dog stagger]")
	main._begin_stage(6)
	main._break_timer = 0.0
	await process_frame
	main.enemies.clear()
	main._stage = main._stage.duplicate()
	main._stage.hotdog_group = 3
	main._hotdog_queue = 0
	main._hotdog_timer = 0.0
	main._update_hotdogs(0.016)
	main._update_hotdogs(0.016)
	var count_dogs := func() -> Array:
		var xs := []
		for e in main.enemies.count:
			if main.enemies.types[e] == EnemyTypes.HOTDOG:
				xs.append(main.enemies.xs[e])
		return xs
	_check((count_dogs.call() as Array).size() == 1, "a group of 3 starts with only one hot dog")
	main._update_hotdogs(tuning.hotdog_stagger * 0.5)
	_check((count_dogs.call() as Array).size() == 1, "the next one waits for the stagger time")
	main._update_hotdogs(tuning.hotdog_stagger * 0.6)
	main._update_hotdogs(tuning.hotdog_stagger + 0.01)
	var dog_xs: Array = count_dogs.call()
	_check(dog_xs.size() == 3, "all 3 arrive one by one")
	_check(absf(dog_xs[0] - dog_xs[1]) >= 1.9 and absf(dog_xs[1] - dog_xs[2]) >= 1.9, "consecutive hot dogs use different lanes")

	print("[patterns]")
	main._begin_stage(0)
	for pn: String in StageTable.PATTERNS:
		main.enemies.clear()
		var made: int = main._spawn_pattern(pn)
		_check(made > 0 and main.enemies.count > 0, "pattern %s spawns enemies (%d)" % [pn, main.enemies.count])
	var has_type := func(t: int) -> bool:
		for e in main.enemies.count:
			if main.enemies.types[e] == t:
				return true
		return false
	main.enemies.clear()
	main._spawn_pattern("wall")
	_check(has_type.call(EnemyTypes.PIZZA) and has_type.call(EnemyTypes.JELLY), "wall = pizzas with jelly behind")
	main.enemies.clear()
	main._spawn_pattern("scatter")
	var sc_min_x := INF
	var sc_max_x := -INF
	var sc_zs := {}
	for e in main.enemies.count:
		sc_min_x = minf(sc_min_x, main.enemies.xs[e])
		sc_max_x = maxf(sc_max_x, main.enemies.xs[e])
		sc_zs[snappedf(main.enemies.zs[e], 0.5)] = true
	_check(main.enemies.count >= 6 and main.enemies.count <= 8, "scatter sends 6-8 jellies")
	_check(sc_max_x - sc_min_x < 7.0 and sc_zs.size() >= 3, "scatter leaves gaps and is not one straight row")
	main.enemies.clear()
	main._spawn_pattern("fries_line")
	var fx: float = main.enemies.xs[0]
	main.enemies.advance(0.3, 1.0)
	_check(has_type.call(EnemyTypes.FRIES) and not is_equal_approx(main.enemies.xs[0], fx), "fries weave sideways")
	main.enemies.clear()
	main.enemies.spawn(EnemyTypes.POPCORN, 0.0, -10.0)
	main.enemies.hps[0] = 0.0
	main.enemies.remove_dead()
	_check(main.enemies.count == 4 and main.enemies.types[0] == EnemyTypes.KERNEL, "popcorn bursts into 4 kernels")

	print("[debug prev stage]")
	main._begin_stage(4)
	main.weapon = Weapons.LASER
	main.weapon_level = 4
	main._debug_prev_stage()
	_check(main.stage_index == 3 and main.weapon == Weapons.SPREAD and main.weapon_level == 1, "Prev stage resets the weapon to SPREAD Lv1")

	print("[weapons]")
	main._begin_stage(0)
	main.bullets.clear()
	main.weapon = Weapons.SPREAD
	main.weapon_level = 3
	main._fire_volley()
	_check(main.bullets.count == 3, "SPREAD Lv3 fires 3 bullets")
	var spread_ok: bool = main.bullets.vxs[0] < 0.0 and main.bullets.vxs[2] > 0.0
	_check(spread_ok, "SPREAD fans out left and right")
	main.bullets.clear()
	main.weapon = Weapons.LASER
	main.weapon_level = 5
	main._fire_volley()
	_check(main.bullets.count == 2 and main.bullets.pierce[0] == 3, "LASER Lv5 fires 2 lines that pierce 3")
	main.bullets.clear()
	main.weapon = Weapons.HOMING
	main.weapon_level = 1
	main.enemies.clear()
	main.enemies.spawn(EnemyTypes.JELLY, 1.8, -10.0)
	main.player.position.x = 0.0
	main._volley = 1
	main._fire_volley()
	var vx0: float = main.bullets.vxs[0]
	for i in 30:
		main._steer_homing(0.05)
		main.bullets.advance(0.05, -40.0)
	_check(main.bullets.count == 1 and main.bullets.xs[0] > 1.0, "HOMING missile curves toward a target in its lock width (x=%.1f)" % main.bullets.xs[0])
	_check(main.bullets.kinds[0] == BulletPool.CARROT and vx0 != 0.0, "missile launches at an angle")
	main.bullets.clear()
	main.enemies.clear()
	main.enemies.spawn(EnemyTypes.JELLY, 4.5, -10.0)
	main._volley = 1
	main._fire_volley()
	var mx: float = main.bullets.xs[0]
	main._steer_homing(0.05)
	main._steer_homing(0.05)
	_check(main.bullets.targets[0] == 0, "HOMING ignores enemies outside its lock width")

	main.bullets.clear()
	main.enemies.clear()
	main.enemies.spawn(EnemyTypes.JELLY, -0.5, -10.0)
	main.enemies.spawn(EnemyTypes.JELLY, 0.5, -12.0)
	main.weapon_level = 3
	main._fire_volley()
	main._steer_homing(0.01)
	_check(main.bullets.count == 2 and main.bullets.targets[0] != main.bullets.targets[1], "HOMING missiles split up over different enemies")

	print("[bouncing donuts]")
	main.enemies.clear()
	var dirs := {}
	for i in 40:
		main.enemies.spawn(EnemyTypes.DONUT, 0.0, -30.0)
		dirs[signf(main.enemies.vxs[i])] = true
	_check(dirs.has(-1.0) and dirs.has(1.0), "donuts pick a random first direction")
	main.enemies.clear()
	main.enemies.spawn(EnemyTypes.DONUT, main.enemies.half_width - 0.1, -30.0)
	main.enemies.vxs[0] = 4.0
	main.enemies.advance(0.1, 1.0)
	_check(main.enemies.vxs[0] == -4.0 and main.enemies.xs[0] <= main.enemies.half_width, "donuts bounce off the wall")
	main.enemies.clear()

	print("[knife aura]")
	main._begin_stage(0)
	main.enemies.clear()
	main.player.position.x = 0.0
	main.knife_level = 1
	main._apply_knife_level()
	var pz := tuning.player_z
	main.enemies.spawn(EnemyTypes.JELLY, 1.0, pz - 0.5)
	main.enemies.spawn(EnemyTypes.JELLY, 0.0, pz - 6.0)
	main.enemies.spawn(EnemyTypes.JELLY, 0.5, pz + 1.0)
	var kills_before: int = main.kills
	main._knife_timer = 0.0
	main._update_knife(0.016)
	_check(main.kills == kills_before + 1 and main.enemies.count == 2, "knife aura cuts food in its front half circle only")
	_check(main._knife_timer > 1.0, "knife aura waits its interval before the next cut")
	_check(main._knife_aura.visible and main._knife_aura.level == 1, "knife aura is shown once owned")
	var k := Pickup.new()
	k.setup(Pickup.KNIFE)
	main._collect(k)
	k.free()
	_check(main.knife_level == 2 and is_equal_approx(main._knife_aura.radius, Weapons.KNIFE_RADIUS[1]), "knife item levels the aura and grows its radius")

	print("[crate drops]")
	main._begin_stage(0)
	main._crate_drops = 0
	var c1 := SupplyCrate.new()
	main.add_child(c1)
	main._crates.append(c1)
	main._open_crate(c1)
	var c2 := SupplyCrate.new()
	main.add_child(c2)
	main._crates.append(c2)
	main._open_crate(c2)
	_check(main._pickups.size() == 4 and main._pickups[0].kind == Pickup.KNIFE and main._pickups[1].kind == Pickup.WEAPON,
			"salad boxes drop knife first, then weapon items")
	main._clear_pickups()

	print("[weapon choice]")
	main._begin_stage(0)
	main.player.position.x = 0.0
	var vxs := {}
	var colors := {}
	for trial in 3:
		main._clear_pickups()
		main._drop_weapon_choice(0.0, -20.0)
		for it: Pickup in main._pickups:
			colors[it.weapon] = true
			vxs[signf(it.vx) if absf(it.vx) > tuning.item_fall_speed * tan(deg_to_rad(tuning.weapon_choice_spread / 4.0)) + 0.01 else 0.0] = true
	_check(main._pickups.size() == 3 and colors.size() == 3, "a weapon choice drops red, blue and green")
	_check(vxs.has(-1.0) and vxs.has(1.0) and vxs.has(0.0), "the three items fly left, straight and right")
	main._clear_pickups()
	main._drop_weapon_choice(0.0, tuning.player_z - 3.0)
	var homing_item: Pickup = null
	for it: Pickup in main._pickups:
		it.vx = 0.0
		it.position.x = float(it.weapon - 1) * 2.5
		if it.weapon == Weapons.HOMING:
			homing_item = it
	main.player.position.x = homing_item.position.x
	for i in 20:
		main._update_pickups(0.05)
	_check(main.weapon == Weapons.HOMING and main._pickups.is_empty(), "taking one choice removes the others")
	main._begin_stage(1)
	_check(main.weapon == Weapons.SPREAD and main.weapon_level == 1, "the next stage starts with SPREAD Lv1 again")

	print("[items]")
	main._begin_stage(0)
	main.weapon = Weapons.SPREAD
	main.weapon_level = 1
	main._drop_item(Pickup.WEAPON, 0.0, -10.0)
	var item: Pickup = main._pickups[0]
	item.weapon = Weapons.SPREAD
	main._collect(item)
	_check(main.weapon == Weapons.SPREAD and main.weapon_level == 2, "same-color weapon item levels up")
	item.weapon = Weapons.LASER
	main._collect(item)
	_check(main.weapon == Weapons.LASER and main.weapon_level == 2, "other color switches weapon and keeps level")
	var p := Pickup.new()
	p.setup(Pickup.POWER)
	main.weapon_level = 2
	main.power = 0
	main._collect(p)
	_check(main.weapon_level == 2 and main.power == 1, "one P only fills a slot at Lv2")
	main._collect(p)
	_check(main.weapon_level == 3 and main.power == 0, "full P slots level the weapon up")
	for i in 7:
		main._collect(p)
	_check(main.weapon_level == Weapons.MAX_LEVEL and main.rush_left == 0.0, "P items reach Lv%d" % Weapons.MAX_LEVEL)
	var blocked: int = main.kcal_blocked
	for i in 4:
		main._collect(p)
	_check(main.weapon_level == Weapons.MAX_LEVEL and is_equal_approx(main.rush_left, tuning.rush_time) and main.kcal_blocked == blocked,
			"full P slots at max level start RUSH instead of giving score")
	main.bullets.clear()
	main.weapon = Weapons.LASER
	main._fire_timer = 0.0
	for i in 60:
		main._update_firing(1.0 / 60.0)
	var rush_shots: int = main.bullets.count
	main.bullets.clear()
	main.rush_left = 0.0
	main._fire_timer = 0.0
	for i in 60:
		main._update_firing(1.0 / 60.0)
	_check(rush_shots > main.bullets.count * 1.3, "RUSH fires faster (%d vs %d)" % [rush_shots, main.bullets.count])
	main.bullets.clear()
	p.free()
	var w0 := item.weapon
	item.update(3.0)
	_check(item.weapon == w0, "weapon items keep their color")
	main.hp = 10
	var water := Pickup.new()
	water.setup(Pickup.WATER)
	main._collect(water)
	water.free()
	_check(main.hp == 10 + tuning.water_heal, "water lowers the kcal gauge")
	main._clear_pickups()
	main.player.position.x = 2.0
	main._drop_item(Pickup.POWER, 2.0, -3.0)
	main._pickups[0].vx = 0.0
	var lv_before: int = main.weapon_level
	main.weapon_level = 1
	for i in 60:
		main._update_pickups(1.0 / 60.0)
	_check(main._pickups.is_empty() and main.weapon_level == 2, "falling item is collected on touch")
	main._drop_item(Pickup.POWER, -4.0, -3.0)
	main._pickups[0].vx = 0.0
	for i in 120:
		main._update_pickups(1.0 / 60.0)
	_check(main._pickups.is_empty() and main.weapon_level == 2, "missed item falls off the field")
	main.weapon_level = lv_before
	main._begin_stage(0)
	_check(main._water_thresholds.size() == tuning.water_per_stage, "water bottles are scheduled per stage")

	print("RESULT: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(1 if _failures > 0 else 0)

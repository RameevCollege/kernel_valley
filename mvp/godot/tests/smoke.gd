extends SceneTree
var errors = 0
func check(ok: bool, label: String):
	if ok: print("PASS ", label)
	else:
		errors += 1
		printerr("FAIL ", label)
func _initialize():
	call_deferred("run")
func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.modal_open and not scene.started, "start menu")
	scene._new_game()
	check(scene.started and not scene.modal_open and scene.phase_time == 95.0, "new game")
	scene.player = Vector2(10.5, 9.5)
	scene._click_world(Vector2(10.5, 10.5))
	check(scene.planted == 1 and scene.seeds == 7, "plant")
	scene._physics_process(20.1)
	scene._click_world(Vector2(10.5, 10.5))
	check(scene.harvested == 1 and scene.crop == 1, "harvest")
	scene.selected_tool = 2
	scene._click_world(Vector2(11.5, 10.5))
	check(scene.tiles["11,10"]["build"] == "turret" and scene.credits == 0, "turret purchase")
	scene.tiles["9,5"] = {"soil": false, "growth": -1.0, "build": "conveyor"}
	scene.tiles["10,5"] = {"soil": false, "growth": -1.0, "build": "conveyor"}
	scene.tiles["11,5"] = {"soil": true, "growth": 20.0, "build": ""}
	var before_crop = scene.crop
	scene._update_conveyors(2.0)
	check(scene.crop == before_crop + 1 and scene.tiles["11,5"]["growth"] == 0.0, "connected conveyor harvest")
	scene.credits = 500
	scene._buy_plot(1)
	check(scene.plots[1] and scene.credits == 350, "adjacent plot purchase")
	scene._close_modal()
	scene.wave = 9
	scene._start_wave()
	check(scene.wave == 10 and scene.phase == "raid" and scene.raid_spawn > 0, "tenth wave")
	scene._spawn_enemy(true)
	var boss = scene.enemies.back()
	scene._damage_enemy(boss, 99999)
	check(scene.weapon == 5 and scene.weapons_owned.has(5), "boss drops weapon")
	scene.enemies.clear()
	scene.raid_spawn = 0
	scene._end_wave()
	check(scene.wave_victory and scene.modal_open and scene.day == 2, "victory")
	scene._close_modal()
	scene.credits = 777
	scene._save_game(false)
	scene.credits = 12
	scene._load_game()
	check(scene.credits == 777 and scene.wave_victory and scene.plots[1] and scene.weapon == 5, "save and reload")
	scene._shop_menu()
	check(scene.modal_open, "shop opens")
	scene._close_modal()
	scene._building_menu()
	check(scene.modal_open, "building menu opens")
	scene._close_modal()
	print("TEST_ERRORS=", errors)
	quit(1 if errors else 0)

extends "res://tests/game_test_tree.gd"

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for frame in count:
		await process_frame

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	failures += int(not ok)

func send_button(code: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = pressed
	root.push_input(event)

func tap(code: JoyButton, hold_frames := 2) -> void:
	send_button(code, true)
	await frames(hold_frames)
	send_button(code, false)
	await frames(2)

func tap_key(code: Key, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		event.shift_pressed = shift
		root.push_input(event)
	await frames(2)

func click(control: Control) -> void:
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await frames(3)

func button_named(panel: Node, caption: String) -> Button:
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == caption and button.is_visible_in_tree():
			return button
	return null

func focused_label() -> String:
	var button := root.gui_get_focus_owner() as Button
	return button.text if button else ""

func run() -> void:
	var game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	await frames(4)
	var menu: Control = game.menu
	menu.developer_session = true
	menu.show_page("Title")
	await frames(5)
	check(focused_label() == "Enter Station", "Title begins at Enter Station")
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(focused_label() == "Operators", "One Down tap moves one option")
	await tap(JOY_BUTTON_DPAD_DOWN, 32)
	check(focused_label() == "Tutorials", "Holding Down on the D-pad does not skip the Tutorials row")
	await tap(JOY_BUTTON_DPAD_UP, 32)
	check(focused_label() == "Operators", "Holding Up on the D-pad moves exactly one option")
	send_button(JOY_BUTTON_DPAD_DOWN, true)
	await frames(4)
	send_button(JOY_BUTTON_DPAD_DOWN, true)
	await frames(4)
	send_button(JOY_BUTTON_DPAD_DOWN, false)
	check(focused_label() == "Tutorials", "Duplicate Down events while held do not move twice")
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(focused_label() == "Settings", "Settings is next after Tutorials")
	await tap(JOY_BUTTON_A)
	check(game.menu.page == "Settings", "The controller opens Settings")
	var settings = menu.find_child("RiftSettingsPanel", true, false)
	if not is_instance_valid(settings):
		finish(1)
		return
	var tab_bar: TabBar = settings.tabs.get_tab_bar()
	for title in ["Audio", "Video", "Gameplay"]:
		for index in settings.tabs.get_tab_count():
			if settings.tabs.get_tab_title(index) == title:
				settings.tabs.current_tab = index
				break
		await frames(5)
		tab_bar.grab_focus()
		var rows: Array[Control] = []
		for item: Control in settings.tabs.get_current_tab_control().find_children("*", "Control", true, false):
			if item.get_viewport() == root and item.is_visible_in_tree() and (item is BaseButton or item is HSlider) and item.focus_mode == Control.FOCUS_ALL:
				if not item is BaseButton or not item.disabled:
					rows.append(item)
		check(rows.size() >= 2, title + " has focusable controls")
		for row in rows:
			await tap(JOY_BUTTON_DPAD_DOWN)
			check(root.gui_get_focus_owner() == row, title + " Down follows menu order")
		for index in range(rows.size() - 2, -1, -1):
			await tap(JOY_BUTTON_DPAD_UP)
			check(root.gui_get_focus_owner() == rows[index], title + " Up follows menu order")
		await tap(JOY_BUTTON_DPAD_UP)
		check(root.gui_get_focus_owner() == tab_bar, title + " returns to the tab strip")
	await test_settings_tabs(settings)
	await tap(JOY_BUTTON_B)
	check(game.menu.page == "Title", "Controller Back returns to the title")
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_Y
	motion.axis_value = 0.8
	root.push_input(motion)
	await frames(24)
	check(focused_label() != "Enter Station" and focused_label() != "Operators", "Holding the analog stick still repeats movement")
	var neutral := InputEventJoypadMotion.new()
	neutral.axis = JOY_AXIS_LEFT_Y
	root.push_input(neutral)
	await test_keyboard_and_mouse(game)
	await test_pause(game)
	await test_coop_pause(game)
	finish(int(failures > 0))

func test_settings_tabs(settings) -> void:
	for title in ["Keyboard & Mouse", "Controller", "Update Game", "Audio", "Video", "Gameplay"]:
		await tap(JOY_BUTTON_RIGHT_SHOULDER)
		check(settings.tabs.get_current_tab_control().name == title, "Right shoulder opens " + title)
		if title == "Keyboard & Mouse":
			var binding: Button = settings.slots["jump:key"]
			await click(binding)
			check(settings.pending_action == "jump", "Mouse starts a key binding")
			await tap_key(KEY_ESCAPE)
			check(settings.pending_action.is_empty() and binding.has_focus(), "Escape cancels the binding and stays in Settings")
		elif title == "Controller":
			var binding: Button = settings.slots["dash:pad"]
			binding.grab_focus()
			await tap(JOY_BUTTON_A)
			check(settings.pending_action == "dash", "Controller starts a button binding")
			await tap(JOY_BUTTON_DPAD_DOWN)
			check(settings.cancel_capture.has_focus(), "D-pad reaches Cancel Binding during capture")
			await tap(JOY_BUTTON_A)
			check(settings.pending_action.is_empty() and binding.has_focus(), "Cancel Binding returns focus to its row")
		elif title == "Video":
			var selector: OptionButton = settings.tabs.get_current_tab_control().find_children("*", "OptionButton", true, false)[0]
			await click(selector)
			check(selector.get_popup().visible, "Mouse opens the resolution list")
			await tap(JOY_BUTTON_B)
			check(is_instance_valid(selector) and not selector.get_popup().visible and selector.has_focus(),
				"Controller Back closes the resolution list and keeps its focus")

func test_keyboard_and_mouse(game) -> void:
	var menu = game.menu
	menu.show_page("Title")
	await frames(3)
	await tap_key(KEY_TAB)
	check(focused_label() == "Operators", "Tab advances to Operators")
	await tap_key(KEY_TAB, true)
	check(focused_label() == "Enter Station", "Shift+Tab moves to the previous title action")
	await tap_key(KEY_DOWN)
	await tap_key(KEY_DOWN)
	await tap_key(KEY_ENTER)
	check(menu.page == "Tutorials", "Keyboard arrows and Enter open Tutorials")
	await tap_key(KEY_ESCAPE)
	check(menu.page == "Title", "Escape returns to the title")
	await click(button_named(menu, "Settings"))
	check(menu.page == "Settings", "Mouse click opens Settings")
	await click(button_named(menu, "Back to Title"))
	check(menu.page == "Title", "Mouse click returns from Settings")
	var saves = load("res://scripts/manual_save_session.gd")
	saves.slot_directory = "user://navigation-test-%d" % OS.get_process_id()
	var slot = saves.new(1)
	check(slot.save_slot() == OK, "Created a scratch operator for roster navigation")
	await click(button_named(menu, "Operators"))
	check(menu.page == "Load Game" and focused_label() == "Play", "Mouse opens the operator roster and focuses its saved slot")
	await tap_key(KEY_TAB)
	check(focused_label() == "Manage", "Tab reaches the saved operator's Manage action")
	await tap_key(KEY_TAB)
	check(focused_label() == "Create Operator", "Tab continues from Manage to the next operator slot")
	await tap_key(KEY_ESCAPE)
	check(menu.page == "Title", "Escape closes the operator roster")
	root.get_node("RiftSettings").show_hub_tips = false
	game.open_home_hub()
	await frames(4)
	await tap_key(KEY_TAB)
	check(menu.is_visible_in_tree() and menu.page == "Inventory" and menu.station_tabs().is_empty(),
		"Tab opens the inventory shortcut in the hub")
	await tap(JOY_BUTTON_B)
	check(not menu.visible, "Controller Back closes the inventory shortcut")
	await tap(JOY_BUTTON_BACK)
	check(menu.is_visible_in_tree() and menu.page == "Inventory", "Controller Select opens the inventory shortcut")
	await tap_key(KEY_ESCAPE)
	game.open_station_panel("Shop")
	await frames(4)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check(focused_label() == "+", "D-pad Right enters purchase quantity")
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_DPAD_LEFT)
	check(focused_label() == "−", "D-pad Left reaches the quantity decrease button")
	await tap(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner().tooltip_text == game.profile.stock[menu.focused_item].name,
		"D-pad Left returns to the selected Marketplace row")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(menu.page == "Fabrication", "Right shoulder switches to Crafting")
	game.profile.core_shards = 50
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(menu.page == "Upgrades", "Right shoulder switches to Core Ascension")
	await tap(JOY_BUTTON_A)
	check(focused_label() == "Install", "Controller Select reaches Install on an affordable talent")
	await tap(JOY_BUTTON_B)
	game.open_station_panel("Cosmetics")
	await frames(4)
	var finish_button := button_named(menu, "Default Finish")
	var frame_picker := finish_button.get_node(finish_button.focus_neighbor_top) as OptionButton
	frame_picker.grab_focus()
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() == finish_button, "D-pad Down enters the Cosmetics finish list")
	await tap(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner().is_in_group(&"operator_preview"), "D-pad Left reaches the Cosmetics preview")
	await tap(JOY_BUTTON_DPAD_UP)
	check(focused_label() == "Expert", "D-pad Up reaches the Cosmetics shortcuts")
	frame_picker.grab_focus()
	await tap(JOY_BUTTON_DPAD_UP)
	check(focused_label() == "Cosmetics", "D-pad can return from the frame picker to the station tabs")
	await tap(JOY_BUTTON_B)
	game.open_station_panel("Sector select")
	await frames(4)
	await tap(JOY_BUTTON_A)
	check(focused_label() == "Deploy", "Controller Select on the sector card reaches Deploy")
	await tap_key(KEY_UP)
	check(root.gui_get_focus_owner() is OptionButton, "Keyboard can reach the difficulty picker from Deploy")
	await tap(JOY_BUTTON_B)
	game.open_station_panel("Social")
	await frames(4)
	var find := button_named(menu, "Find Friends")
	await click(find)
	check(menu.get_node_or_null("FindFriendsPopup") != null, "Mouse opens Find Friends")
	await tap(JOY_BUTTON_B)
	check(menu.get_node_or_null("FindFriendsPopup") == null and find.has_focus(), "Controller Back closes Find Friends and restores focus")
	await tap_key(KEY_ESCAPE)

func test_pause(game) -> void:
	game.start_game(false)
	await frames(3)
	game.profile.inventory["patch_kit"] = 3
	await tap_key(KEY_ESCAPE)
	check(paused and focused_label() == "Resume", "Escape opens the pause menu")
	await click(button_named(game.pause_menu, "Settings"))
	check(game.pause_menu.find_child("RiftSettingsPanel", true, false) != null, "Mouse opens Settings from Pause")
	await tap_key(KEY_ESCAPE)
	check(paused and focused_label() == "Resume", "Escape returns from Settings without resuming the mission")
	var readout = game.pause_menu.find_child("OperatorInventory", true, false)
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(readout.sections.current_tab == 1, "Right shoulder opens mission Inventory")
	await click(readout.inventory_tiles["patch_kit"])
	check(readout.quick_cancel.visible and readout.selected_supply == "patch_kit", "Mouse starts a quick-slot assignment")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(readout.sections.current_tab == 2 and readout.selected_supply.is_empty() and not readout.quick_cancel.visible,
		"Switching to Map dismisses the pending assignment")
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check(readout.sections.current_tab == 1 and not readout.quick_cancel.visible, "Returning to Inventory has no stale cancel button")
	await tap(JOY_BUTTON_B)
	check(not paused, "Controller Back resumes the mission")

func test_coop_pause(game) -> void:
	for in_mission in [false, true]:
		var overlay = load("res://scripts/coop_pause_menu.gd").new()
		overlay.in_mission = in_mission
		overlay.profile = game.profile
		overlay.operator = func(): return game.player
		overlay.configure_map = game.configure_mission_map
		game.add_child(overlay)
		overlay.open()
		await frames(3)
		await tap(JOY_BUTTON_DPAD_DOWN)
		check(focused_label() == "Settings", "Co-op Pause moves from Resume to Settings")
		await tap(JOY_BUTTON_A)
		check(is_instance_valid(overlay.settings_page), "Controller opens co-op Settings")
		await tap_key(KEY_ESCAPE)
		check(overlay.is_open() and focused_label() == "Settings", "Escape returns to co-op Pause")
		await click(button_named(overlay, "Leave Mission…" if in_mission else "Leave Party…"))
		check(focused_label() == "Stay in Party", "Mouse opens the co-op leave confirmation")
		await tap(JOY_BUTTON_B)
		check(overlay.is_open() and focused_label() == "Resume", "Controller Back dismisses the co-op leave confirmation")
		await click(overlay.resume_button)
		check(not overlay.is_open(), "Mouse resumes co-op")
		overlay.queue_free()
		await frames(3)

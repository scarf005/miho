extends GutTest
## Menu pages over the game.


func before_each() -> void:
	Keys.reset()


func after_all() -> void:
	Keys.reset()


func _press(key: String) -> InputEventKey:
	var e := Keys.event(key)
	e.pressed = true
	return e


func _text(panel: Dictionary) -> String:
	return Info.plain(panel.rows.map(func(r): return r.map(func(run): return [run[0] + " "])))


func test_help_lists_every_action_with_its_current_keys() -> void:
	Keys.bind(&"explore", ["Shift+X"])
	var menu := Menu.new()
	menu.open(&"help")
	var text := _text(menu.panel())
	for action in Keys.ACTIONS:
		var shared: bool = action.begins_with("pick_") or action.begins_with("slot_")
		if not shared and not Keys.MOVES.has(action):
			assert_string_contains(text, Keys.ACTIONS[action][0])
	assert_string_contains(text, "자동 탐험 Shift+X")
	assert_string_contains(text, "계단으로 가기 >")
	assert_string_contains(text, "부적 고르기 1 2 3 4 5 6 7")
	assert_false(text.contains("1 2 3 4 5 6 7 8"), "one key per talisman Miho can hold")
	assert_string_contains(text, " Q W E A S D ", "the saved spells share a row")
	assert_string_contains(text, "살펴보기 X")
	assert_string_contains(text, "기록 Ctrl+P, P")
	assert_string_contains(text, "살피는 중")


## Where the run that reads `text` is drawn on the page: [row, column], the first found.
func _cell(rows: Array, text: String) -> Array:
	for k in rows.size():
		var x := 2.0
		for run: Array in rows[k]:
			x = Keywords.column(run, x)
			if run[0] == text:
				return [k, x]
			x += Term.text_cells(run[0])
	return []


func test_help_draws_each_set_of_move_keys_as_a_square_with_the_wait_key_inside() -> void:
	Keys.bind(&"move_nw", ["Kp 7", "Q"])
	var menu := Menu.new()
	menu.open(&"help", Vector2i(66, 30))
	var rows: Array = menu.panel().rows
	for square in [
		["Q", "K", "U", "H", ".", "L", "B", "J", "N"], ["7", "8", "9", "4", "5", "6", "1", "2", "3"]
	]:
		var at: Array = square.map(func(t): return _cell(rows, t))
		assert_false(at.has([]), "every key of %s is drawn" % [square])
		for k in 9:
			assert_eq(at[k][0], at[0][0] + k / 3, "%s on its row" % square[k])
			if k % 3 > 0:
				assert_gt(at[k][1], at[k - 1][1], "%s right of the key before it" % square[k])
		for k in 3:
			assert_eq(at[k + 3][1] - at[k][1], at[k + 6][1] - at[k + 3][1], "a straight column")


func test_help_says_what_the_throw_key_does_on_its_own_row() -> void:
	var menu := Menu.new()
	menu.open(&"help")
	var text := _text(menu.panel())
	assert_string_contains(text, "이동 · 공격 · 던지기 Enter, 키패드 Enter, Space")


func test_help_keeps_the_screens_apart_from_the_run_and_debug_keys() -> void:
	var menu := Menu.new()
	menu.open(&"help", Vector2i(66, 30))
	var rows: Array = menu.panel().rows
	var screens: Array = _cell(rows, "화면")
	var game: Array = _cell(rows, "게임")
	for name in ["도감", "기록", "도움말"]:
		var at: Array = _cell(rows, name)
		assert_true(at[0] > screens[0] and at[0] < game[0], "%s under 화면" % name)
	for action in [&"restart", &"regenerate", &"debug", &"cheat"]:
		var at: Array = _cell(rows, Keys.ACTIONS[action][0])
		assert_gt(at[0], game[0], "%s under 게임" % action)
		assert_lt(absf(at[1] - game[1]), 2.0, "%s in the column of 게임" % action)


func test_help_fits_a_1280_by_720_screen_in_two_columns() -> void:
	var menu := Menu.new()
	menu.open(&"help", Vector2i(66, 30))
	var rows: Array = menu.panel().rows
	assert_lte(rows.size(), PanelView.fits(30, 0), "no scrolling")
	for row: Array in rows:
		assert_lte(PanelView.end(row), 66.0, Messages.plain(row))
	menu.open(&"help", Vector2i(40, 30))
	assert_gt(menu.panel().rows.size(), PanelView.fits(30, 0), "one column on a narrow screen")
	for row: Array in menu.panel().rows:
		assert_lte(PanelView.end(row), 40.0, Messages.plain(row))


func test_help_scrolls_and_esc_closes_it() -> void:
	var menu := Menu.new()
	menu.open(&"help")
	assert_eq(menu.key(_press("Down")), &"")
	assert_eq(menu.key(_press("J")), &"")
	assert_eq(menu.list.top, 2)
	assert_eq(menu.key(_press("Escape")), &"close")


func _log(lines: int) -> Menu:
	var menu := Menu.new()
	for i in lines:
		menu.log_rows.append([["줄 %d" % i, Palette.TEXT]])
	menu.open(&"log")
	return menu


func test_a_page_that_is_only_read_lights_no_row_and_its_keys_scroll_it() -> void:
	var menu := _log(40)
	var fits := menu.sized().fits
	var last := 40 - fits
	assert_eq(menu.list.top, last, "it opens on the newest")
	menu.point(last + 1)
	for k in 40:
		assert_false(PanelView.acts(menu.panel(), k), "no bar on row %d" % k)
	menu.key(_press("Up"))
	assert_eq(menu.list.top, last - 1, "Up scrolls a row")
	menu.key(_press("Down"))
	menu.key(_press("Down"))
	assert_eq(menu.list.top, 0, "Down from the end wraps to the start")
	menu.key(_press("Up"))
	assert_eq(menu.list.top, last, "Up from the start wraps to the end")
	menu.key(_press("Home"))
	menu.key(_press("PageDown"))
	assert_eq(menu.list.top, fits)
	menu.key(_press("End"))
	assert_eq(menu.list.top, last)
	assert_eq(menu.click(last + 1, -1), &"", "a click acts on nothing")
	assert_eq(menu.list.top, last)


func test_a_page_that_is_only_read_scrolls_from_its_end_after_the_screen_grows() -> void:
	var menu := _log(40)
	menu.room = Vector2i(40, 30)
	var last := 40 - menu.sized().fits
	assert_eq(menu.panel().top, last, "the end is nearer now")
	menu.key(_press("Up"))
	assert_eq(menu.list.top, last - 1, "Up goes a row up from the end shown")


func test_the_log_marks_the_first_line_of_each_round_and_lines_up_the_text() -> void:
	var messages := Messages.new()
	for line in [["가", 1], ["나", 1], ["다", 2], ["라", 4], ["마", 4], ["바", 4]]:
		messages.add_text(line[0], line[1])
	var rows := Menu.log_of(messages.lines)
	var marked := []
	var starts := {}
	for k in rows.size():
		if rows[k][0][0] != "":
			marked.append(k)
		var text_at: Array = _cell(rows, messages.lines[k].text)
		assert_eq(text_at[0], k)
		starts[text_at[1]] = true
	assert_eq(marked, [0, 2, 3], "three rounds")
	assert_eq(starts.size(), 1, "every line starts in one column")


func test_the_log_marks_a_round_on_a_new_storey_whose_clock_reads_the_same() -> void:
	var messages := Messages.new()
	for depth in [2, 3]:
		var w := World.create(7)
		w.round_no = 3
		w.rounds = depth
		messages.add_round(w, w, [{t = &"ascend", depth = depth}])
	assert_eq(messages.lines.size(), 2)
	var rows := Menu.log_of(messages.lines)
	assert_ne(rows[0][0][0], "")
	assert_ne(rows[1][0][0], "", "a round of its own")


func test_a_line_over_the_map_fades_by_the_rounds_of_the_run_across_a_climb() -> void:
	var m: Node = Built.main()
	add_child_autofree(m)
	m.new_run(3)
	m.state = &"play"
	m.messages.lines.clear()
	m.world.round_no = 40
	m.world.rounds = 40
	m.say("가")
	m.world.round_no = 0
	m.world.rounds = 41
	m.show_log()
	assert_eq(m.term.log_lines.size(), 1, "a round after it, on the next storey")
	m.world.round_no = 1
	m.world.rounds = 41 + m.LOG_FADE
	m.show_log()
	assert_true(m.term.log_lines.is_empty(), "gone once its rounds have passed")


func test_the_log_page_shows_the_round_marks() -> void:
	var m: Node = Built.main()
	add_child_autofree(m)
	m.new_run(3)
	m.state = &"play"
	m.messages.lines.clear()
	m.messages.add_text("가", 1)
	m.messages.add_text("나", 2)
	m.panels.open(&"log")
	assert_eq(m.term.panel.rows, Menu.log_of(m.messages.lines))


func test_the_bar_lights_a_spell_but_not_the_line_of_an_empty_spellbook() -> void:
	var menu := Menu.new()
	menu.open(&"spells")
	assert_false(PanelView.acts(menu.panel(), 0))
	menu.queued = Spell.make([Cards.FOX])
	menu.open(&"spells")
	assert_true(PanelView.acts(menu.panel(), 0))


func _options() -> Menu:
	var menu := Menu.new()
	menu.open(&"options")
	return menu


func _select(menu: Menu, row: StringName) -> void:
	menu.list.selected = (
		Menu.OPTIONS.find(row) if menu.page == &"options" else Keys.ACTIONS.keys().find(row)
	)


func test_options_step_and_wrap() -> void:
	var menu := _options()
	_select(menu, &"volume")
	assert_eq(menu.key(_press("Left")), &"changed")
	assert_eq(menu.settings.volume, 90)
	for i in 12:
		menu.key(_press("Left"))
	assert_eq(menu.settings.volume, 0, "stops at 0")
	var volume: Array = menu.panel().rows[Menu.OPTIONS.find(&"volume")]
	assert_eq(volume[1][0], "꺼짐", "silence is shown where the volume is set")
	_select(menu, &"music")
	assert_eq(menu.settings.music, 60, "music starts below the effects")
	menu.key(_press("Right"))
	assert_eq(menu.settings.music, 70)
	assert_eq(menu.settings.volume, 0, "the music row leaves the master volume alone")
	for i in 12:
		menu.key(_press("Right"))
	assert_eq(menu.settings.music, 100, "stops at 100")
	for i in 12:
		menu.key(_press("Left"))
	assert_eq(menu.settings.music, 0, "stops at 0")
	var music: Array = menu.panel().rows[Menu.OPTIONS.find(&"music")]
	assert_eq(music[0][0], "음악 크기")
	assert_eq(music[1][0], "꺼짐", "silence is shown where the music is set")
	_select(menu, &"zoom")
	var seen := []
	for i in Settings.ZOOMS.size():
		assert_eq(menu.use(), &"changed")
		seen.append(menu.settings.zoom)
	assert_eq(seen, [1.0, 1.25, 1.5, 0.0])
	_select(menu, &"crt")
	assert_eq(menu.settings.crt, 50)
	menu.key(_press("Right"))
	assert_eq(menu.settings.crt, 60)
	for i in 12:
		menu.key(_press("Left"))
	assert_eq(menu.settings.crt, 0, "stops at 0")
	var crt: Array = menu.panel().rows[Menu.OPTIONS.find(&"crt")]
	assert_eq(crt[1][0], "꺼짐", "no effect is shown where the strength is set")
	menu.key(_press("Right"))
	assert_eq(menu.panel().rows[Menu.OPTIONS.find(&"crt")][1][0], "10")
	_select(menu, &"restart")
	menu.use()
	assert_eq(menu.use(), &"restart")
	_select(menu, &"close")
	assert_eq(menu.use(), &"close")
	assert_eq(menu.key(_press("Escape")), &"close")


func _restart_label(menu: Menu) -> String:
	return menu.panel().rows[Menu.OPTIONS.find(&"restart")][0][0]


func test_the_first_use_of_the_restart_row_asks_and_the_second_acts() -> void:
	var menu := Menu.new()
	menu.open(&"options")
	_select(menu, &"restart")
	var name := _restart_label(menu)
	assert_eq(menu.key(_press("Enter")), &"ask")
	assert_ne(_restart_label(menu), name, "the row asks")
	assert_eq(menu.key(_press("Enter")), &"restart")


func test_moving_off_the_restart_row_or_esc_takes_the_question_back() -> void:
	var menu := Menu.new()
	menu.open(&"options")
	_select(menu, &"restart")
	var name := _restart_label(menu)
	menu.use()
	menu.key(_press("Down"))
	assert_eq(_restart_label(menu), name)
	menu.key(_press("Up"))
	assert_eq(_restart_label(menu), name, "coming back does not bring the question back")
	assert_eq(menu.use(), &"ask")
	assert_eq(menu.key(_press("Escape")), &"", "Esc takes it back and leaves the page open")
	assert_eq(_restart_label(menu), name)
	assert_eq(menu.use(), &"ask", "and the next use asks again")


func test_a_click_on_another_row_takes_the_restart_question_back() -> void:
	var menu := Menu.new()
	menu.open(&"options")
	_select(menu, &"restart")
	var name := _restart_label(menu)
	var row := Menu.OPTIONS.find(&"restart")
	assert_eq(menu.click(row, -1), &"ask")
	assert_eq(menu.click(Menu.OPTIONS.find(&"crt"), -1), &"changed", "another row is used")
	assert_eq(_restart_label(menu), name)
	assert_eq(menu.click(row, -1), &"ask")


func test_the_seed_is_a_row_of_the_options_that_enter_asks_to_copy() -> void:
	var menu := Menu.new()
	menu.seed_value = 2715675124
	menu.open(&"options")
	_select(menu, &"seed")
	var row: Array = menu.panel().rows[menu.list.selected]
	assert_string_contains(Messages.plain(row), "2715675124")
	assert_eq(menu.key(_press("Enter")), &"seed")
	assert_string_contains(Messages.plain(menu.panel().rows[menu.list.selected]), "2715675124")


func test_the_options_open_on_continue_and_the_keys_pass_over_the_blank_rows() -> void:
	var menu := Menu.new()
	menu.open(&"options", Vector2i(40, 9))
	var listed := menu._listed()
	assert_eq(listed[menu.list.selected], &"close", "Enter at once goes on with the run")
	var blank := []
	for k in listed.size():
		if listed[k] == &"":
			blank.append(k)
			assert_false(PanelView.acts(menu.panel(), k), "no bar on blank row %d" % k)
	assert_eq(blank.size(), 2, "three groups")
	var seen := {}
	for i in listed.size() * 2:
		menu.key(_press("Down"))
		seen[listed[menu.list.selected]] = true
	assert_false(seen.has(&""))
	assert_eq(seen.size(), listed.size() - blank.size(), "every row is reached")
	menu.key(_press("Home"))
	assert_eq(menu.list.selected, 0)
	menu.key(_press("Up"))
	assert_eq(menu.list.selected, listed.size() - 1, "Up from the first row wraps to the last")
	menu.key(_press("Down"))
	assert_eq(menu.list.selected, 0, "and Down back")
	for k in listed.size():
		for key in ["PageUp", "PageDown"]:
			menu.list.selected = 0 if listed[k] == &"" else k
			menu.key(_press(key))
			assert_ne(listed[menu.list.selected], &"", "%s from row %d" % [key, k])
	menu.list.selected = 0
	assert_eq(menu.click(blank[0], -1), &"", "a click on a blank row does nothing")
	assert_eq(menu.list.selected, 0)


func test_the_credits_row_opens_the_notices_and_esc_goes_back_to_it() -> void:
	for title in [false, true]:
		var menu := Menu.new()
		menu.open(&"options", Vector2i(60, 30))
		menu.title = title
		var row := menu._listed().find(&"credits")
		assert_gt(row, menu._listed().find(&""), "with the screens")
		menu.list.selected = row
		assert_eq(menu.key(_press("Enter")), &"")
		assert_eq(menu.page, &"credits")
		assert_eq(menu.key(_press("Escape")), &"")
		assert_eq([menu.page, menu.list.selected], [&"options", row])


func test_the_credits_show_godot_and_every_notice_file_and_only_scroll() -> void:
	var squeeze := func(s: String) -> String: return s.replace(" ", "").replace("\t", "")
	for cols in [60, 40]:
		var menu := Menu.new()
		menu.open(&"credits", Vector2i(cols, 30))
		var shown := menu.panel()
		var text := " ".join(
			shown.rows.map(func(r): return "".join(r.map(func(run): return run[0])))
		)
		text = squeeze.call(text)
		assert_string_contains(text, squeeze.call(Engine.get_license_text().get_slice("\n", 0)))
		for license: String in Engine.get_license_info():
			assert_string_contains(text, license)
		for n: Array in Menu.NOTICES:
			var file := FileAccess.get_file_as_string(n[2])
			assert_gt(file.length(), 0, n[2])
			assert_string_contains(text, squeeze.call(n[0] + " " + n[1]))
			for line in file.strip_edges().split("\n", false):
				assert_string_contains(text, squeeze.call(line), n[2])
		var widest: float = shown.rows.reduce(func(w, r): return maxf(w, PanelView.end(r)), 0.0)
		assert_lte(widest, cols - 2.0, "every line fits a screen %d cells wide" % cols)
		assert_false(PanelView.acts(shown, 0), "no row to select")
		menu.key(_press("PageDown"))
		assert_gt(menu.list.top, 0)
		assert_eq(menu.key(_press("Escape")), &"close")


func test_the_values_of_the_options_line_up_past_the_longest_name() -> void:
	var menu := _options()
	var columns := {}
	var widest := 0.0
	for row: Array in menu.panel().rows:
		if row.size() > 1:
			columns[Keywords.column(row[1], 0.0)] = true
			widest = maxf(widest, PanelView.end([row[0]]))
	assert_eq(columns.size(), 1, "one column")
	assert_gt(columns.keys()[0], widest)
	assert_lte(columns.keys()[0] - widest, 3.0, "a short gap away")


func test_options_can_save_and_quit() -> void:
	var menu := _options()
	assert_string_contains(_text(menu.panel()), "저장하고 끝내기")
	_select(menu, &"quit")
	assert_eq(menu.use(), &"quit")
	assert_eq(menu.key(_press("Enter")), &"quit")


func test_a_new_key_leaves_the_action_that_had_it() -> void:
	var menu := _options()
	_select(menu, &"keys")
	menu.use()
	assert_eq(menu.page, &"keys")
	_select(menu, &"explore")
	menu.key(_press("Enter"))
	assert_true(menu.waiting)
	assert_eq(menu.key(_press("Shift")), &"", "a modifier alone waits on")
	assert_eq(menu.key(_press("Shift+K")), &"changed")
	assert_eq(Keys.keys_of(&"explore"), ["O", "Shift+K"] as Array[String])
	menu.key(_press("Enter"))
	assert_eq(menu.key(_press("K")), &"changed")
	assert_eq(Keys.keys_of(&"move_n"), ["Up", "Kp 8"] as Array[String], "K left moving up")
	assert_eq(Keys.action_of(_press("K")), &"explore")


func test_keys_clear_cancel_and_reset() -> void:
	var menu := _options()
	_select(menu, &"keys")
	menu.use()
	_select(menu, &"rest")
	assert_eq(menu.key(_press("Delete")), &"changed")
	assert_true(Keys.keys_of(&"rest").is_empty())
	menu.key(_press("Enter"))
	assert_eq(menu.key(_press("Escape")), &"", "Esc stops waiting")
	assert_false(menu.waiting)
	assert_true(Keys.keys_of(&"rest").is_empty())
	menu.list.selected = Keys.ACTIONS.size()
	assert_eq(menu.use(), &"changed")
	assert_eq(Keys.keys_of(&"rest"), ["Z"] as Array[String])
	assert_eq(menu.key(_press("Escape")), &"")
	assert_eq(menu.page, &"options")


func test_the_spellbook_lists_the_queue_then_the_saved_spells_and_a_slot_key_saves_one() -> void:
	var menu := Menu.new()
	menu.settings.spells = {&"slot_2": "orb+fire"}
	menu.queued = Spell.make([Cards.FOX, Cards.FOX, Cards.FIRE])
	menu.open(&"spells")
	var text := _text(menu.panel())
	assert_eq(menu.panel().rows.size(), 2, "the queue, then the saved spell")
	assert_string_contains(text, "불 여우불 2발")
	assert_string_contains(text, "불 구슬")
	assert_false(menu.panel().detail.is_empty(), "the selected spell's effect")
	assert_eq(menu.key(_press("Q")), &"changed")
	assert_eq(menu.settings.spells, {&"slot_1": "fox+fox+fire", &"slot_2": "orb+fire"})
	assert_eq(menu.key(_press("Q")), &"changed")
	assert_eq(menu.settings.spells, {&"slot_2": "orb+fire"}, "the same key again clears it")
	assert_eq(menu.use(), &"cast")
	assert_eq(menu.chosen.key(), "fox+fox+fire")


func test_an_empty_spellbook_says_so_and_enter_closes_it() -> void:
	var menu := Menu.new()
	menu.open(&"spells")
	assert_string_contains(_text(menu.panel()), "저장한 주문도 없다")
	assert_eq(menu.use(), &"close")


func test_the_one_row_of_an_empty_spellbook_stays_selected_whatever_the_key() -> void:
	var menu := Menu.new()
	menu.open(&"spells")
	for key in ["Up", "Down", "PageUp", "PageDown", "Home", "End"]:
		menu.key(_press(key))
		assert_eq(menu.list.selected, 0, key)


func test_the_keys_page_wraps_and_a_click_selects_a_row_without_binding() -> void:
	var menu := _options()
	_select(menu, &"keys")
	menu.use()
	menu.key(_press("Up"))
	assert_eq(
		menu.list.selected, Keys.ACTIONS.size(), "up from the first row reaches the reset row"
	)
	assert_eq(menu.click(2, -1), &"", "the click on an action starts the wait")
	assert_eq(menu.list.selected, 2)
	assert_true(menu.waiting)
	assert_eq(menu.click(4, -1), &"", "a click while a key is awaited does nothing")
	assert_eq(menu.list.selected, 2)


func test_a_click_lowers_a_full_slider_to_nothing() -> void:
	var menu := _options()
	for option: StringName in [&"volume", &"music", &"crt"]:
		menu.settings.set(option, 90)
		var row := Menu.OPTIONS.find(option)
		assert_eq(menu.click(row, -1), &"changed", option)
		assert_eq(menu.settings.get(option), 100, option)
		menu.click(row, -1)
		assert_eq(menu.settings.get(option), 0, "%s goes round" % option)
		menu.click(row, -1)
		assert_eq(menu.settings.get(option), 10, option)
	_select(menu, &"crt")
	menu.settings.crt = 100
	menu.key(_press("Right"))
	assert_eq(menu.settings.crt, 100, "the Right key stops at the top")


func test_a_detail_too_tall_for_the_screen_stays_under_the_list_and_scrolls_to_its_end() -> void:
	var menu := Menu.new()
	var spell := Spell.make(Guise.RECIPE[Guise.CLOAK])
	var all := SpellInfo.spell(spell)
	menu.queued = spell
	menu.open(&"spells", Vector2i(40, 12))
	assert_gt(all.size(), 12 - 5, "the spell's detail is taller than the screen")
	var shown: Dictionary = menu.panel()
	assert_eq(shown.detail.size(), 12 - 5)
	assert_eq(shown.detail[0], all[0])
	assert_true(shown.aside_down)
	menu.scroll_by(99, true)
	shown = menu.panel()
	assert_eq(shown.detail.back(), all.back())
	assert_false(shown.aside_down)
	assert_true(shown.aside_up)
	menu.scroll_by(-99, true)
	assert_eq(menu.panel().detail[0], all[0])


func test_clearing_the_slot_of_the_last_spell_keeps_the_selection_on_the_list() -> void:
	var menu := Menu.new()
	menu.settings.spells = {&"slot_1": "orb+fire", &"slot_2": "fox+fire"}
	menu.open(&"spells", Vector2i(60, 24))
	menu.list.selected = 1
	menu.save(&"slot_2")
	assert_eq(menu.list.selected, 0)
	assert_eq(menu.panel().rows.size(), 1)


func test_esc_from_a_link_returns_to_the_log_where_it_was_scrolled() -> void:
	var menu := _log(80)
	for i in 5:
		menu.key(_press("Up"))
	var top: int = menu.panel().top
	menu.link("소음")
	assert_eq(menu.page, &"codex")
	menu.key(_press("Escape"))
	assert_eq(menu.page, &"log")
	assert_eq(menu.panel().top, top)


func test_esc_from_a_link_returns_to_the_help_page_where_it_was_and_then_to_the_options() -> void:
	var menu := _options()
	menu.room = Vector2i(40, 18)
	_select(menu, &"help")
	menu.use()
	for i in 6:
		menu.key(_press("Down"))
	assert_eq(menu.panel().top, 6)
	menu.link("소음")
	menu.key(_press("Escape"))
	assert_eq(menu.page, &"help")
	assert_eq(menu.panel().top, 6, "scrolled as it was")
	assert_eq(menu.key(_press("Escape")), &"")
	assert_eq(menu.page, &"options")
	assert_eq(menu.panel().selected, Menu.OPTIONS.find(&"help"), "on the row it opened")


func test_esc_from_a_link_in_the_codex_returns_to_the_part_of_the_example_it_left() -> void:
	var menu := Menu.new()
	menu.open(&"codex", Vector2i(66, 30))
	menu.codex.go(1)
	menu.codex.select(0)
	menu.key(_press("BracketRight"))
	menu.key(_press("BracketRight"))
	var before := menu.panel()
	assert_eq(menu.codex.part, 2)
	menu.link("소음")
	assert_ne(menu.panel().aside, before.aside, "another entry")
	menu.key(_press("Escape"))
	assert_eq(menu.codex.part, 2)
	assert_eq(menu.panel().aside, before.aside, "the text of that part")


func _alone(key: int, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = down
	e.ctrl_pressed = down and key == KEY_CTRL
	return e


func test_a_modifier_let_go_alone_binds_and_one_held_with_a_key_binds_the_pair() -> void:
	var menu := _options()
	_select(menu, &"keys")
	menu.use()
	_select(menu, &"unpick")
	menu.key(_press("Delete"))
	menu.key(_press("Enter"))
	assert_eq(menu.key(_alone(KEY_CTRL, true)), &"", "held, it waits on")
	assert_true(menu.waiting)
	assert_eq(menu.key(_alone(KEY_CTRL, false)), &"changed")
	assert_eq(Keys.keys_of(&"unpick"), ["Ctrl"] as Array[String])
	assert_false(menu.waiting)
	_select(menu, &"explore")
	menu.key(_press("Enter"))
	menu.key(_alone(KEY_CTRL, true))
	assert_eq(menu.key(_press("Ctrl+K")), &"changed")
	assert_eq(menu.key(_alone(KEY_CTRL, false)), &"", "let go after the key")
	assert_eq(Keys.keys_of(&"explore"), ["O", "Ctrl+K"] as Array[String])
	assert_eq(Keys.keys_of(&"unpick"), ["Ctrl"] as Array[String])


func test_a_key_let_go_on_a_page_does_nothing() -> void:
	var menu := _options()
	var e := _press("Down")
	e.pressed = false
	assert_eq(menu.key(e), &"")
	assert_eq(menu.panel().selected, Menu.OPTIONS.find(&"close"))


func test_the_selection_stays_on_a_spell_saved_to_another_slot() -> void:
	var menu := Menu.new()
	menu.settings.spells = {&"slot_1": "orb+fire", &"slot_3": "orb+water"}
	menu.open(&"spells")
	assert_eq(menu.spells()[menu.panel().selected].key(), "orb+fire")
	assert_eq(menu.key(_press("D")), &"changed")
	assert_eq(menu.settings.spells, {&"slot_3": "orb+water", &"slot_6": "orb+fire"})
	assert_eq(menu.spells()[menu.panel().selected].key(), "orb+fire", "on the spell moved")
	menu.key(_press("D"))
	assert_eq(menu.settings.spells, {&"slot_3": "orb+water"}, "cleared")
	assert_eq(menu.panel().selected, 0, "kept on the list")

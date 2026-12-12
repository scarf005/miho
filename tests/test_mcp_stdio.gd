extends GutTest
## The MCP server as an agent meets it: JSON lines into src/mcp/server.gd on stdin, where
## every JSON number is a float, and one reply line each on stdout.


## The replies of a server fed `requests`, one per line, and what it wrote to stderr.
func _serve(requests: Array) -> Dictionary:
	var args := ["--headless", "--no-header", "--path", ProjectSettings.globalize_path("res://")]
	var info := OS.execute_with_pipe(OS.get_executable_path(), args + ["-s", "src/mcp/server.gd"])
	var stdio: FileAccess = info.stdio
	for r in requests:
		stdio.store_line(r)
	stdio.store_line("")
	var replies := []
	while replies.size() < requests.size() and OS.is_process_running(info.pid):
		var line := stdio.get_line()
		if line != "":
			replies.append(JSON.parse_string(line))
	while OS.is_process_running(info.pid):
		OS.delay_msec(10)
	return {replies = replies, stderr = info.stderr.get_as_text()}


func _call(id: int, name: String, args: Dictionary) -> String:
	return JSON.stringify(
		{jsonrpc = "2.0", id = id, method = "tools/call", params = {name = name, arguments = args}}
	)


func _act(id: int, args: Dictionary) -> String:
	return _call(id, "act", args)


func test_arguments_of_the_wrong_type_get_an_error_result_and_no_script_error() -> void:
	var out := _serve(
		[
			_call(1, "new_game", {seed = 7}),
			_act(2, {action = "move", dir = 7}),
			_act(3, {action = "cast", spells = [{cards = ["fox"], dir = 7}]}),
			_act(4, {action = "cast", spells = [{cards = [3], dir = "e"}]}),
			_act(5, {action = "cast", spells = [{cards = ["fox"]}]}),
			_act(6, {action = "dispel", kind = 2}),
			_call(7, "look", {x = "a", y = 1}),
		]
	)
	assert_eq(out.replies.size(), 7)
	assert_false(out.replies[0].result.isError, "a float seed starts a game")
	for reply: Dictionary in out.replies.slice(1):
		assert_true(reply.result.get("isError", false), JSON.stringify(reply))
		assert_false(reply.result.get("content", []).is_empty(), JSON.stringify(reply))
	assert_string_contains(out.replies[1].result.content[0].text, "dir")
	assert_false(out.stderr.contains("SCRIPT ERROR"), out.stderr)


func test_whole_numbers_from_json_work_as_integers() -> void:
	var out := _serve(
		[
			_call(1, "new_game", {seed = 7}),
			_call(2, "look", {x = 2, y = 9}),
			_act(3, {action = "travel", x = 3, y = 9}),
		]
	)
	assert_false(out.replies[1].result.isError, out.replies[1].result.content[0].text)
	assert_false(out.stderr.contains("SCRIPT ERROR"), out.stderr)


func test_every_act_after_the_game_is_over_says_so() -> void:
	var tools := GameTools.new()
	tools.handle(JSON.parse_string(_call(1, "new_game", {seed = 7})))
	tools.world.outcome = &"dead"
	for args: Dictionary in [
		{action = "explore"},
		{action = "rest"},
		{action = "stairs"},
		{action = "travel", x = 3, y = 9},
		{action = "wait"},
		{action = "move", dir = "e"},
		{action = "dispel", kind = "guise"},
	]:
		var reply: Dictionary = tools.handle(JSON.parse_string(_act(2, args)))
		assert_true(reply.result.isError, args.action)
		assert_string_contains(reply.result.content[0].text, "game is over")


func test_dispelling_a_buff_miho_does_not_have_says_so() -> void:
	var tools := GameTools.new()
	tools.handle(JSON.parse_string(_call(1, "new_game", {seed = 7})))
	var reply: Dictionary = tools.handle(
		JSON.parse_string(_act(2, {action = "dispel", kind = "guise"}))
	)
	assert_true(reply.result.isError)
	var text: String = reply.result.content[0].text
	assert_string_contains(text, "guise")
	assert_false(text.contains("cast"), text)

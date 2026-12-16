module cmd

fn test_tool_cmd_without_args_is_a_usage_error() {
	assert tool_cmd([])! == 2
}

fn test_tool_cmd_rejects_unknown_tool() {
	assert tool_cmd(['no-such-tool'])! == 2
}

module cmd

fn claude_pre_tool_use(command string) string {
	return [
		'{',
		'  "session_id": "abc",',
		'  "hook_event_name": "PreToolUse",',
		'  "tool_name": "Bash",',
		'  "tool_input": {',
		'    "command": "${command}",',
		'    "description": "list files",',
		'    "timeout": 120000',
		'  }',
		'}',
	].join('\n')
}

fn test_claude_hook_rewrites_a_bash_command() {
	got := claude_hook_answer(claude_pre_tool_use('git status'))
	assert got.contains('"hookEventName":"PreToolUse"')
	assert got.contains('"command":"vtok git status"')
	assert got.contains('"description":"list files"')
	assert got.contains('"timeout":120000')
}

fn test_claude_hook_leaves_other_calls_alone() {
	assert claude_hook_answer(claude_pre_tool_use('rm -rf build')) == ''
	assert claude_hook_answer('not json') == ''
	assert claude_hook_answer('{"hook_event_name":"PostToolUse","tool_name":"Bash","tool_input":{"command":"git status"}}') == ''
	assert claude_hook_answer('{"hook_event_name":"PreToolUse","tool_name":"Edit","tool_input":{"command":"git status"}}') == ''
}

fn test_claude_settings_merge_from_empty() {
	merged := claude_settings_merge('') or { panic('merge') }
	assert merged.contains('"PreToolUse"')
	assert merged.contains('"matcher": "Bash|PowerShell"')
	assert merged.contains('"command": "vtok"')
	assert merged.contains('"hook"')
	assert merged.contains('"claude"')
}

fn test_claude_settings_merge_preserves_existing() {
	existing := '{"model":"opus","hooks":{"Stop":[{"hooks":[{"type":"command","command":"notify"}]}]}}'
	merged := claude_settings_merge(existing) or { panic('merge') }
	assert merged.contains('"model": "opus"')
	assert merged.contains('notify')
	assert merged.contains('"PreToolUse"')
}

fn test_claude_settings_merge_is_idempotent() {
	once := claude_settings_merge('') or { panic('merge') }
	twice := claude_settings_merge(once) or { panic('merge') }
	assert twice.split('vtok').len - 1 == 1
}

fn test_claude_settings_merge_rejects_bad_shapes() {
	if _ := claude_settings_merge('not json') {
		assert false, 'invalid JSON must be rejected'
	}
	if _ := claude_settings_merge('{"hooks":[]}') {
		assert false, 'a non-object hooks value must be rejected'
	}
	if _ := claude_settings_merge('{"hooks":{"PreToolUse":{}}}') {
		assert false, 'a non-array PreToolUse value must be rejected'
	}
	if _ := claude_settings_merge('[1,2]') {
		assert false, 'a non-object root must be rejected'
	}
}

fn test_claude_settings_merge_keeps_unrelated_vtok_hooks() {
	existing := '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"vtok gain"}]}]}}'
	merged := claude_settings_merge(existing) or { panic('merge') }
	assert merged.contains('vtok gain')
	assert merged.contains('"hook"')
	assert merged.contains('"claude"')
	again := claude_settings_merge(merged) or { panic('merge') }
	assert again.split('vtok').len - 1 == 2
}

fn test_claude_settings_merge_keeps_other_pre_tool_use_groups() {
	existing := '{"hooks":{"PreToolUse":[{"matcher":"Edit","hooks":[{"type":"command","command":"lint"}]}]}}'
	merged := claude_settings_merge(existing) or { panic('merge') }
	assert merged.contains('lint')
	assert merged.contains('vtok')
}

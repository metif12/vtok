module cmd

fn test_hook_answer_rewrites_known_commands() {
	got := hook_answer('git status')
	assert got.starts_with('{"command":')
	assert got.contains('vtok git status')
}

fn test_hook_answer_is_empty_for_unknown_commands() {
	assert hook_answer('rm -rf build') == '{}'
	assert hook_answer('') == '{}'
}

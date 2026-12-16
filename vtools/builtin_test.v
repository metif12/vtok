module vtools

fn test_registry_has_every_tool() {
	names := tool_names()
	for name in ['cat', 'find', 'grep', 'head', 'ls', 'sort', 'tail', 'wc'] {
		assert name in names, '${name} missing from the builtin registry'
	}
}

fn test_registry_rejects_unknown_commands() {
	names := tool_names()
	assert ('rm' in names) == false
	assert ('cd' in names) == false
	assert ('v' in names) == false
}

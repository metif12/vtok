module vtools

fn test_registry_has_every_tool() {
	names := tool_names()
	for name in ['cat', 'dir', 'find', 'grep', 'head', 'ls', 'sort', 'tail', 'tree', 'wc'] {
		assert name in names, '${name} missing from the builtin registry'
	}
}

fn test_registry_rejects_unknown_commands() {
	names := tool_names()
	assert ('rm' in names) == false
	assert ('cd' in names) == false
	assert ('v' in names) == false
}

fn test_registry_finds_tools() {
	mut found := false
	if _ := find_tool('ls') {
		found = true
	}
	assert found
	if _ := find_tool('rm') {
		assert false, 'rm must not be registered as a builtin'
	}
}

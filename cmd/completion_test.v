module cmd

fn test_completion_scripts() {
	bash := completion_script('bash') or { panic('bash') }
	assert bash.contains('complete -F _vtok vtok')
	assert bash.contains('recall')

	zsh := completion_script('zsh') or { panic('zsh') }
	assert zsh.contains('#compdef vtok')
	assert zsh.contains('_describe')

	fish := completion_script('fish') or { panic('fish') }
	assert fish.contains('complete -c vtok')
	assert fish.contains("'__fish_use_subcommand'")

	pwsh := completion_script('powershell') or { panic('powershell') }
	assert pwsh.contains('Register-ArgumentCompleter')
	assert pwsh.contains("'mcp'")
}

fn test_completion_lists_every_dispatched_command() {
	// Every first argument dispatch knows must be offered, and benchmark was
	// once missing because it was added after this list.
	for word in ['gain', 'init', 'rewrite', 'hook', 'version', 'tools', 'bypass', 'recall', 'read',
		'mcp', 'session', 'discover', 'config', 'completion', 'benchmark'] {
		assert word in completion_words, '${word} missing from completion'
	}
}

fn test_completion_unknown_shell() {
	if _ := completion_script('nope') {
		assert false, 'an unknown shell must not get a script'
	}
	assert completion_cmd([])! == 2
	assert completion_cmd(['nope'])! == 2
	assert completion_cmd(['bash'])! == 0
	assert completion_cmd(['-h'])! == 0
	assert completion_cmd(['--help'])! == 0
}

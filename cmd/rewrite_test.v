module cmd

fn test_split_command_simple() {
	tokens, simple := split_command('v test ./...')
	assert simple
	assert tokens == ['v', 'test', './...']
}

fn test_split_command_quotes() {
	tokens, simple := split_command("git log --format='%h %s'")
	assert simple
	assert tokens == ['git', 'log', '--format=%h %s']
}

fn test_split_command_rejects_shell_syntax() {
	for cmd in ['v test | head', 'v test && v build .', 'git status > out.txt', 'echo $(whoami)'] {
		_, simple := split_command(cmd)
		assert !simple, 'expected ${cmd} to be rejected as compound'
	}
}

fn test_rewrite_prefixes_known_commands() {
	assert rewrite_command('v test ./...') or { '' } == 'vtok v test ./...'
	assert rewrite_command('git status') or { '' } == 'vtok git status'
	assert rewrite_command('ls -la') or { '' } == 'vtok ls -la'
}

fn test_rewrite_leaves_everything_else_alone() {
	for cmd in ['rm -rf build', 'v test | head', 'vtok v test', '', 'cd src && v test'] {
		if r := rewrite_command(cmd) {
			assert false, 'unexpected rewrite of "${cmd}": ${r}'
		}
	}
}

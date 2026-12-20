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

fn test_rewrite_git_global_options() {
	assert rewrite_command('git -C sub status') or { '' } == 'vtok git -C sub status'
	assert rewrite_command('git --no-pager diff') or { '' } == 'vtok git --no-pager diff'
}

fn test_split_command_keeps_windows_paths_on_windows() {
	$if windows {
		tokens, simple := split_command('C:\\v\\v.exe test .')
		assert simple
		assert tokens == ['C:\\v\\v.exe', 'test', '.']
		assert rewrite_command('C:\\v\\v.exe test .') or { '' } == 'vtok C:\\v\\v.exe test .'
		assert rewrite_command('.\\v.exe test .') or { '' } == 'vtok .\\v.exe test .'
	}
}

fn test_split_command_rejects_unclosed_quote() {
	for cmd in ['v test "unclosed', "git status 'unclosed"] {
		_, simple := split_command(cmd)
		assert !simple, 'expected ${cmd} to be rejected as incomplete'
	}
}

fn test_split_command_rejects_multiple_commands_on_separate_lines() {
	tokens, simple := split_command('v test\nrm -rf build')
	assert !simple
	assert tokens.len > 0
	if r := rewrite_command('v test\nrm -rf build') {
		assert false, 'unexpected rewrite: ${r}'
	}
}

fn test_split_command_rejects_trailing_escape() {
	$if !windows {
		_, simple := split_command('v test foo\\')
		assert !simple
	}
}

fn test_split_command_keeps_quoted_separators() {
	tokens, simple := split_command("grep 'a|b' file")
	assert simple
	assert tokens == ['grep', 'a|b', 'file']
}

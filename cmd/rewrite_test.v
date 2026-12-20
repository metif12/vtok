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
	for cmd in ['rm -rf build', 'vtok v test', '', 'echo $(whoami)'] {
		if r := rewrite_command(cmd) {
			assert false, 'unexpected rewrite of "${cmd}": ${r}'
		}
	}
}

fn test_rewrite_compound_commands_per_segment() {
	assert rewrite_command('cd src && v test') or { '' } == 'cd src && vtok v test'
	assert rewrite_command('git status; ls -la') or { '' } == 'vtok git status; vtok ls -la'
	assert rewrite_command('v test | head') or { '' } == 'vtok v test | vtok head'
	assert rewrite_command('rm -rf build && v build .') or { '' } == 'rm -rf build && vtok v build .'
	assert rewrite_command('v test 2>&1 | tail') or { '' } == 'v test 2>&1 | vtok tail'
	assert rewrite_command('vtok v test && v build') or { '' } == 'vtok v test && vtok v build'
}

fn test_rewrite_compound_rejects_unsafe_lines() {
	for cmd in ['echo $(whoami)', '(v test)', 'v test `whoami`', 'v test "unclosed'] {
		if r := rewrite_command(cmd) {
			assert false, 'unexpected rewrite of ${cmd}: ${r}'
		}
	}
}

fn test_rewrite_segments_preserve_spacing() {
	assert rewrite_command('v test  &&  git status') or { '' } == 'vtok v test  &&  vtok git status'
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

fn test_rewrite_multiple_commands_on_separate_lines() {
	tokens, simple := split_command('v test\nrm -rf build')
	assert !simple
	assert tokens.len > 0
	// Only the compressible first line is prefixed; the second stays as typed.
	assert rewrite_command('v test\nrm -rf build') or { '' } == 'vtok v test\nrm -rf build'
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

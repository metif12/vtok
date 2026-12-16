module runner

fn test_resolvable_known_program() {
	$if windows {
		assert resolvable('cmd.exe')
	} $else {
		assert resolvable('sh')
	}
}

fn test_resolvable_missing_program() {
	assert !resolvable('vtok-definitely-not-a-real-command-123')
}

fn test_run_echo() {
	$if windows {
		res := run(['cmd', '/c', 'echo hello'])!
		assert res.output.trim_space() == 'hello'
		assert res.exit_code == 0
	} $else {
		res := run(['sh', '-c', 'echo hello'])!
		assert res.output.trim_space() == 'hello'
		assert res.exit_code == 0
	}
}

fn test_exit_code_is_passed_through() {
	$if windows {
		res := run(['cmd', '/c', 'exit 3'])!
		assert res.exit_code == 3
	} $else {
		res := run(['sh', '-c', 'exit 3'])!
		assert res.exit_code == 3
	}
}

fn test_stderr_is_merged() {
	$if windows {
		res := run(['cmd', '/c', 'echo oops 1>&2'])!
		assert res.output.contains('oops')
	} $else {
		res := run(['sh', '-c', 'echo oops 1>&2'])!
		assert res.output.contains('oops')
	}
}

fn test_missing_command_is_an_error() {
	if res := run(['vtok-definitely-not-a-real-command-123']) {
		assert false, 'a missing command must not run: exit ${res.exit_code}'
	}
}

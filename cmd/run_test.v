module cmd

import cache
import os
import stats

// with_isolated_stats points the stats store at a temp dir for one test and
// restores the previous environment afterwards.
fn with_isolated_stats(f fn (string)) {
	dir := os.join_path(os.vtmp_dir(), 'vtok-cmd-test-${os.getpid()}')
	old := os.getenv('VTOK_DATA_DIR')
	os.setenv('VTOK_DATA_DIR', dir, true)
	defer {
		if old == '' {
			os.unsetenv('VTOK_DATA_DIR')
		} else {
			os.setenv('VTOK_DATA_DIR', old, true)
		}
		// Cleanup only; a leftover temp dir changes no test result.
		os.rmdir_all(dir) or {}
	}
	f(dir)
}

fn resolver_always(_ string) bool {
	return true
}

fn resolver_never(_ string) bool {
	return false
}

fn test_needs_builtin_when_executable_is_missing() {
	assert needs_builtin('ls', 'ls', resolver_never)
	assert needs_builtin('grep', 'grep', resolver_never)
}

fn test_real_executable_wins_over_builtin() {
	assert !needs_builtin('ls', 'ls', resolver_always)
}

fn test_no_builtin_for_unknown_commands() {
	assert !needs_builtin('rm', 'rm', resolver_never)
	assert !needs_builtin('v', 'v', resolver_never)
}

fn test_run_command_records_stats() {
	with_isolated_stats(fn (dir string) {
		assert dir != ''
		$if windows {
			code := run_command(['cmd', '/c', 'echo hi'], false)!
			assert code == 0
		} $else {
			code := run_command(['sh', '-c', 'echo hi'], false)!
			assert code == 0
		}
		records := stats.load()
		assert records.len == 1
		assert records[0].exit == 0
		assert records[0].raw > 0
		assert records[0].cwd != ''
	})
}

fn test_run_outcome_reports_and_caches() {
	with_isolated_stats(fn (dir string) {
		assert dir != ''
		os.mkdir_all(dir) or { panic(err) }
		file := os.join_path(dir, 'long.txt')
		mut body := ''
		for i in 0 .. 200 {
			body += 'line ${i}\n'
		}
		os.write_file(file, body) or { panic(err) }
		// cat exists everywhere and prints the same bytes either way, so the
		// outcome is platform independent.
		outcome := run_outcome(['cat', file], RunOptions{})!
		assert outcome.exit == 0
		assert outcome.raw == body.len
		assert outcome.out < outcome.raw
		assert outcome.saved == outcome.raw - outcome.out
		assert outcome.filter == 'cat'
		assert outcome.cache != ''
		assert outcome.text.contains('lines hidden')
		assert (cache.read(outcome.cache) or { '' }) == body
	})
}

fn test_run_command_keeps_the_exit_code() {
	with_isolated_stats(fn (dir string) {
		assert dir != ''
		$if windows {
			code := run_command(['cmd', '/c', 'exit 3'], false)!
			assert code == 3
		} $else {
			code := run_command(['sh', '-c', 'exit 3'], false)!
			assert code == 3
		}
		records := stats.load()
		assert records.len == 1
		assert records[0].exit == 3
	})
}

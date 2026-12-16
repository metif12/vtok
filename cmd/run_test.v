module cmd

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

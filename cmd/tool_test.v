module cmd

import os
import stats

fn test_tool_cmd_without_args_is_a_usage_error() {
	assert tool_cmd([])! == 2
}

fn test_tool_cmd_rejects_unknown_tool() {
	assert tool_cmd(['no-such-tool'])! == 2
}

fn test_tool_cmd_records_stats_like_the_wrapper() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_tool_cmd_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	old := os.getenv('VTOK_DATA_DIR')
	os.setenv('VTOK_DATA_DIR', dir, true)
	defer {
		if old == '' {
			os.unsetenv('VTOK_DATA_DIR')
		} else {
			os.setenv('VTOK_DATA_DIR', old, true)
		}
		os.rmdir_all(dir) or {}
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'one\ntwo\n') or { panic(err) }
	assert tool_cmd(['cat', file])! == 0
	records := stats.load()
	assert records.len == 1
	assert records[0].cmd == 'cat ${file}'
	assert records[0].exit == 0
}

module stats

import os

fn rotation_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_stats_rotate_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	os.setenv('VTOK_DATA_DIR', dir, true)
	return dir
}

fn test_rotation_moves_a_large_file() {
	dir := rotation_test_dir('large')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := stats_path()
	os.write_file(path, 'x'.repeat(100)) or { panic(err) }
	rotate_if_large(path, i64(10))
	assert !os.exists(path)
	assert os.exists(path + '.1')
}

fn test_rotation_keeps_a_small_file() {
	dir := rotation_test_dir('small')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := stats_path()
	os.write_file(path, 'x'.repeat(10)) or { panic(err) }
	rotate_if_large(path, i64(100))
	assert os.exists(path)
	assert !os.exists(path + '.1')
}

fn test_record_still_works_after_rotation() {
	dir := rotation_test_dir('record')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := stats_path()
	os.write_file(path, 'x'.repeat(100)) or { panic(err) }
	rotate_if_large(path, i64(10))
	record(Record{
		cmd:    'ls'
		filter: 'ls'
		raw:    10
		out:    4
	}) or { panic(err) }
	records := load()
	assert records.len == 1
	assert records[0].cmd == 'ls'
}

module stats

import os

fn fresh_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), name)
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	return dir
}

fn use_data_dir(dir string) string {
	old := os.getenv('VTOK_DATA_DIR')
	os.setenv('VTOK_DATA_DIR', dir, true)
	return old
}

fn drop_data_dir(old string, dir string) {
	os.setenv('VTOK_DATA_DIR', old, true)
	os.rmdir_all(dir) or {}
}

fn test_data_dir_honors_vtok_data_dir() {
	dir := fresh_test_dir('vtok_store_override')
	old := use_data_dir(dir)
	defer {
		drop_data_dir(old, dir)
	}
	assert data_dir() == dir
	assert stats_path() == os.join_path(dir, 'stats.jsonl')
}

fn test_load_without_file_is_empty() {
	dir := fresh_test_dir('vtok_store_missing')
	old := use_data_dir(dir)
	defer {
		drop_data_dir(old, dir)
	}
	assert load().len == 0
}

fn test_record_and_load_roundtrip() {
	dir := fresh_test_dir('vtok_store_roundtrip')
	old := use_data_dir(dir)
	defer {
		drop_data_dir(old, dir)
	}
	record(Record{
		ts:     1704067200
		cmd:    'git status'
		filter: 'git'
		raw:    1000
		out:    200
		exit:   0
	}) or { panic(err) }
	record(Record{
		ts:     1704153600
		cmd:    'v test'
		filter: 'v'
		raw:    500
		out:    100
		exit:   1
	}) or { panic(err) }
	loaded := load()
	assert loaded.len == 2
	assert loaded[0].ts == 1704067200
	assert loaded[0].cmd == 'git status'
	assert loaded[0].filter == 'git'
	assert loaded[0].raw == 1000
	assert loaded[0].out == 200
	assert loaded[0].exit == 0
	assert loaded[1].cmd == 'v test'
	assert loaded[1].exit == 1
}

fn test_load_skips_unreadable_lines() {
	dir := fresh_test_dir('vtok_store_skip')
	old := use_data_dir(dir)
	defer {
		drop_data_dir(old, dir)
	}
	record(Record{
		cmd: 'ok'
		raw: 10
		out: 5
	}) or { panic(err) }
	mut f := os.open_append(stats_path()) or { panic(err) }
	f.writeln('this is not json') or {}
	f.writeln('') or {}
	f.close()
	loaded := load()
	assert loaded.len == 1
	assert loaded[0].cmd == 'ok'
}

fn test_record_creates_missing_directories() {
	base := fresh_test_dir('vtok_store_mkdir')
	dir := os.join_path(base, 'nested', 'data')
	old := use_data_dir(dir)
	defer {
		drop_data_dir(old, base)
	}
	record(Record{
		cmd: 'x'
	}) or { panic(err) }
	assert os.exists(stats_path())
}

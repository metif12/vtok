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
	archives := stats_archives(path)
	assert archives.len == 1
	assert archives[0].starts_with('stats.jsonl.')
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
	assert stats_archives(path).len == 0
}

fn test_load_reads_archives_before_the_live_file() {
	dir := rotation_test_dir('load')
	defer {
		os.rmdir_all(dir) or {}
	}
	record(Record{
		cmd:    'old'
		filter: 'ls'
		raw:    10
		out:    4
	}) or { panic(err) }
	os.mv(stats_path(), stats_path() + '.1700000000') or { panic(err) }
	record(Record{
		cmd:    'new'
		filter: 'ls'
		raw:    10
		out:    4
	}) or { panic(err) }
	records := load()
	assert records.len == 2
	assert records[0].cmd == 'old'
	assert records[1].cmd == 'new'
}

fn test_archives_are_capped() {
	dir := rotation_test_dir('cap')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := stats_path()
	for i in 0 .. 6 {
		os.write_file(path + '.${1700000000 + i}', 'x') or { panic(err) }
	}
	prune_archives(path, 2)
	assert stats_archives(path) == ['stats.jsonl.1700000004', 'stats.jsonl.1700000005']
}

fn test_rotation_never_replaces_an_archive() {
	dir := rotation_test_dir('unique')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := stats_path()
	os.write_file(path + '.1700000000', 'history') or { panic(err) }
	os.write_file(path, 'x'.repeat(100)) or { panic(err) }
	rotate_if_large(path, i64(10))
	kept := os.read_file(os.join_path(dir, 'stats.jsonl.1700000000')) or { '' }
	assert kept == 'history'
	assert stats_archives(path).len == 2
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
	// The pre-rotation garbage line is skipped, the new record is read.
	assert records.len == 1
	assert records[0].cmd == 'ls'
}

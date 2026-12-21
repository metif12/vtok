module cache

import os
import time

// cache_test_dir points the cache at a fresh temp directory for one test.
// Every test in this file sets its own directory, so no restore is needed.
fn cache_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_cache_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.setenv('VTOK_DATA_DIR', dir, true)
	return dir
}

fn test_normalize() {
	assert normalize('42') == '000042'
	assert normalize('000042') == '000042'
	assert normalize('0') == '000000'
	assert normalize('1234567') == '1234567'
	assert normalize('') == ''
	assert normalize('abc') == ''
	assert normalize('-1') == ''
	assert normalize('1701234567890-4321') == '1701234567890-4321'
	assert normalize('1701234567890-4321-2') == '1701234567890-4321-2'
	assert normalize('12-') == ''
	assert normalize('12-3x') == ''
}

fn test_store_read_and_latest() {
	dir := cache_test_dir('store')
	defer {
		os.rmdir_all(dir) or {}
	}
	first := store('one\n', 'cat a') or { panic(err) }
	second := store('two\n', 'git status') or { panic(err) }
	assert first != ''
	assert second != first
	assert (read(first) or { panic('missing first') }) == 'one\n'
	assert (read(second) or { panic('missing second') }) == 'two\n'
	assert (latest() or { panic('missing latest') }) == 'two\n'
	assert (latest_id() or { panic('missing latest id') }) == second
	assert ids() == [first, second]
}

fn test_store_empty_is_a_noop() {
	dir := cache_test_dir('empty')
	defer {
		os.rmdir_all(dir) or {}
	}
	assert store('', 'nothing') or { panic(err) } == ''
	assert ids().len == 0
}

fn test_entry_metadata() {
	dir := cache_test_dir('entry')
	defer {
		os.rmdir_all(dir) or {}
	}
	id := store('abc', 'ls -la') or { panic(err) }
	e := entry(id) or { panic('missing entry') }
	assert e.id == id
	assert e.cmd == 'ls -la'
	assert e.size == 3
	assert e.ts > 0
	if _ := entry('999999') {
		assert false, 'entry of a missing id must be none'
	}
}

fn test_prune_by_entries_and_bytes() {
	dir := cache_test_dir('prune')
	defer {
		os.rmdir_all(dir) or {}
	}
	mut stored := []string{}
	for i in 1 .. 4 {
		stored << store('entry ${i}\n', 'cmd ${i}') or { panic(err) }
	}
	// Judge pruning as if an hour had passed: fresh entries are protected.
	later := time.now().unix() + 3600
	prune_entries(2, i64(1 << 30), later)
	assert ids() == [stored[1], stored[2]]
	// A byte budget smaller than one entry keeps only the newest.
	prune_entries(100, i64(5), later)
	assert ids() == [stored[2]]
}

fn test_prune_keeps_fresh_entries() {
	dir := cache_test_dir('fresh')
	defer {
		os.rmdir_all(dir) or {}
	}
	mut stored := []string{}
	for i in 1 .. 4 {
		stored << store('entry ${i}\n', 'cmd ${i}') or { panic(err) }
	}
	// Would delete everything but the newest if the entries were old.
	prune(1, i64(1))
	assert ids() == stored
}

fn test_prune_removes_old_orphan_metadata() {
	dir := cache_test_dir('orphan')
	defer {
		os.rmdir_all(dir) or {}
	}
	outputs := os.join_path(dir, 'outputs')
	os.mkdir_all(outputs) or { panic(err) }
	orphan := os.join_path(outputs, '1700000000000-1.json')
	os.write_file(orphan, '{"id":"1700000000000-1"}') or { panic(err) }
	// Fresh orphans are protected, old ones are removed.
	prune_entries(10, i64(1 << 30), time.now().unix())
	assert os.exists(orphan)
	prune_entries(10, i64(1 << 30), time.now().unix() + 3600)
	assert !os.exists(orphan)
}

fn test_store_leaves_no_temp_files() {
	dir := cache_test_dir('tmp_clean')
	defer {
		os.rmdir_all(dir) or {}
	}
	store('data', 'cmd') or { panic(err) }
	for entry in os.ls(os.join_path(dir, 'outputs')) or { []string{} } {
		assert !entry.ends_with('.tmp'), 'leftover ${entry}'
	}
}

fn test_legacy_numeric_ids_still_read() {
	dir := cache_test_dir('legacy')
	defer {
		os.rmdir_all(dir) or {}
	}
	os.mkdir_all(dir) or { panic(err) }
	legacy := os.join_path(dir, 'outputs', '000001.txt')
	os.mkdir_all(os.dir(legacy)) or { panic(err) }
	os.write_file(legacy, 'legacy\n') or { panic(err) }
	assert (read('1') or { panic('missing legacy') }) == 'legacy\n'
	assert (read('000001') or { panic('missing legacy') }) == 'legacy\n'
}

fn test_latest_prefers_new_ids_over_legacy() {
	dir := cache_test_dir('latest_legacy')
	defer {
		os.rmdir_all(dir) or {}
	}
	fresh := store('fresh\n', 'ls') or { panic(err) }
	os.mkdir_all(os.join_path(dir, 'outputs')) or { panic(err) }
	os.write_file(os.join_path(dir, 'outputs', '999999.txt'), 'old\n') or { panic(err) }
	assert (latest() or { panic('missing latest') }) == 'fresh\n'
	assert (latest_id() or { panic('missing latest id') }) == fresh
}

fn test_slice_lines() {
	text := 'a\nb\nc\n'
	assert slice_lines(text, 2, 3) == 'b\nc\n'
	assert slice_lines(text, 1, 1) == 'a'
	assert slice_lines(text, 0, 0) == text
	assert slice_lines(text, 5, 9) == ''
	assert slice_lines(text, 3, 2) == ''
	assert slice_lines('', 1, 2) == ''
}

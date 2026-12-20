module cache

import os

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
}

fn test_store_read_and_latest() {
	dir := cache_test_dir('store')
	defer {
		os.rmdir_all(dir) or {}
	}
	first := store('one\n', 'cat a') or { panic(err) }
	second := store('two\n', 'git status') or { panic(err) }
	assert first == '000001'
	assert second == '000002'
	assert (read('1') or { panic('missing 1') }) == 'one\n'
	assert (read('000002') or { panic('missing 2') }) == 'two\n'
	assert (latest() or { panic('missing latest') }) == 'two\n'
	assert (latest_id() or { panic('missing latest id') }) == '000002'
	assert ids() == ['000001', '000002']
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
	for i in 1 .. 4 {
		store('entry ${i}\n', 'cmd ${i}') or { panic(err) }
	}
	prune(2, i64(1 << 30))
	assert ids() == ['000002', '000003']
	// A byte budget smaller than one entry keeps only the newest.
	prune(100, i64(5))
	assert ids() == ['000003']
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

module cmd

import cache
import os

// recall_test_dir points the cache at a fresh temp directory for one test.
fn recall_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_recall_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	os.setenv('VTOK_DATA_DIR', dir, true)
	return dir
}

fn test_recall_render_reads_the_cache() {
	dir := recall_test_dir('render')
	defer {
		os.rmdir_all(dir) or {}
	}
	id := cache.store('one\ntwo\nthree\n', 'cat x') or { panic(err) }

	full := recall_render([])
	assert full.code == 0
	assert !full.error
	assert full.text == 'one\ntwo\nthree\n'

	range := recall_render(['--lines', '2:3'])
	assert range.code == 0
	assert range.text == 'two\nthree\n'

	env := recall_render(['--json', id])
	assert env.code == 0
	assert env.text.contains('"id":"${id}"')
	assert env.text.contains('"text":"one\\ntwo\\nthree\\n"')

	listed := recall_render(['--list'])
	assert listed.code == 0
	assert listed.text.contains(id)
	assert listed.text.contains('cat x')
}

fn test_recall_render_errors() {
	dir := recall_test_dir('errors')
	defer {
		os.rmdir_all(dir) or {}
	}
	missing := recall_render(['999999'])
	assert missing.code == 1
	assert missing.error
	assert missing.text.contains('no cached output')

	bad_lines := recall_render(['--lines', 'x'])
	assert bad_lines.code == 2
	assert bad_lines.error

	unknown := recall_render(['--nope'])
	assert unknown.code == 2
	assert unknown.error

	help := recall_render(['--help'])
	assert help.code == 0
	assert help.text.contains('usage: vtok recall')
}

fn test_recall_parse_range() {
	r := recall_parse_range('10:20') or { panic('range') }
	assert r.from == 10
	assert r.to == 20
	open := recall_parse_range(':5') or { panic('open range') }
	assert open.from == 0
	assert open.to == 5
	tail := recall_parse_range('7:') or { panic('tail range') }
	assert tail.from == 7
	assert tail.to == 0
	if _ := recall_parse_range('x:2') {
		assert false, 'a non-numeric bound must be rejected'
	}
	if _ := recall_parse_range('1') {
		assert false, 'a range needs a colon'
	}
	if _ := recall_parse_range('1:2:3') {
		assert false, 'a range has exactly two bounds'
	}
}

fn test_cache_hint_only_when_it_stays_smaller() {
	text := 'x'.repeat(100)
	hinted := cache_hint(text, '000007', 200)
	assert hinted.starts_with(text)
	assert hinted.contains('vtok recall 000007')
	assert hinted.len < 200
	assert cache_hint(text, '000007', 120) == text
	assert cache_hint(text, '', 200) == text
}

fn test_cache_hint_keeps_existing_newline() {
	text := 'x'.repeat(100) + '\n'
	hinted := cache_hint(text, '000001', 200)
	assert !hinted.contains('\n\n')
}

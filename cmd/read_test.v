module cmd

import os

fn read_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_read_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	return dir
}

fn read_test_v_source() string {
	return [
		'module demo',
		'',
		'import os',
		'',
		'// Point is a coordinate.',
		'pub struct Point {',
		'pub:',
		'    x int',
		'    y int',
		'}',
		'',
		'// add sums two numbers.',
		'pub fn add(a int, b int) int {',
		'    mut total := a',
		'    total += b',
		'    if total > 0 {',
		'        println(total)',
		'    }',
		'    for i in 0 .. 10 {',
		'        total += i',
		'    }',
		'    println(total)',
		'    return total',
		'}',
		'',
		'pub fn empty() {',
		'}',
	].join('\n') + '\n'
}

fn test_read_summarizes_v_bodies_away() {
	dir := read_test_dir('v')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'demo.v')
	content := read_test_v_source()
	os.write_file(path, content) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert !got.error
	assert got.text.contains('pub fn add(a int, b int) int {')
	assert got.text.contains('// add sums two numbers.')
	assert got.text.contains('x int')
	assert !got.text.contains('println(total)'), got.text
	assert !got.text.contains('mut total')
	assert got.text.contains('10 body lines omitted')
	assert got.text.len < content.len
}

fn test_read_full_prints_every_byte() {
	dir := read_test_dir('full')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'demo.v')
	content := read_test_v_source()
	os.write_file(path, content) or { panic(err) }

	got := read_render(['--full', path])
	assert got.code == 0
	assert got.text == content
}

fn test_read_line_range() {
	dir := read_test_dir('range')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'demo.v')
	os.write_file(path, read_test_v_source()) or { panic(err) }

	got := read_render(['--lines', '1:2', path])
	assert got.code == 0
	assert got.text == 'module demo\n'
}

fn test_read_refuses_binary() {
	dir := read_test_dir('binary')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'blob.bin')
	os.write_file(path, 'abc\x00def') or { panic(err) }

	got := read_render([path])
	assert got.code == 1
	assert got.error
	assert got.text.contains('binary file')
}

fn test_read_errors() {
	missing := read_render(['vtok_read_no_such_file'])
	assert missing.code == 1
	assert missing.error

	unknown := read_render(['--nope'])
	assert unknown.code == 2
	assert unknown.error
	assert unknown.text.contains("unknown option '--nope'")

	no_file := read_render([])
	assert no_file.code == 2
	assert no_file.error

	help := read_render(['--help'])
	assert help.code == 0
	assert help.text.contains('usage: vtok read')
}

fn test_read_windows_long_plain_text() {
	dir := read_test_dir('window')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'notes.txt')
	mut body := ''
	for i in 0 .. 200 {
		body += 'line ${i}\n'
	}
	os.write_file(path, body) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text.contains('line 0')
	assert got.text.contains('line 199')
	assert !got.text.contains('line 150')
	assert got.text.contains('60 lines hidden')
}

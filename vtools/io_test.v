module vtools

import os

fn line_reader_fixture(name string, content string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_line_reader_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	path := os.join_path(dir, 'input.txt')
	os.write_file(path, content) or { panic(err) }
	return path
}

fn collect(path string) []string {
	mut reader := new_line_reader(path) or { panic(err) }
	defer {
		reader.close()
	}
	mut lines := []string{}
	for {
		line := reader.next() or { break }
		lines << line
	}
	return lines
}

fn test_line_reader_keeps_terminators_exactly() {
	path := line_reader_fixture('exact', 'a\nb\r\nc')
	defer {
		os.rmdir_all(os.dir(path)) or {}
	}
	assert collect(path) == ['a\n', 'b\r\n', 'c']
}

fn test_line_reader_empty_file() {
	path := line_reader_fixture('empty', '')
	defer {
		os.rmdir_all(os.dir(path)) or {}
	}
	assert collect(path).len == 0
}

fn test_line_reader_spans_buffers() {
	mut body := ''
	for i in 0 .. 5000 {
		body += 'line ${i}\n'
	}
	path := line_reader_fixture('large', body)
	defer {
		os.rmdir_all(os.dir(path)) or {}
	}
	lines := collect(path)
	assert lines.len == 5000
	assert lines[0] == 'line 0\n'
	assert lines[4999] == 'line 4999\n'
}

fn test_line_reader_missing_file() {
	if _ := new_line_reader('vtok_line_reader_no_such_file') {
		assert false, 'opening a missing file must fail'
	}
}

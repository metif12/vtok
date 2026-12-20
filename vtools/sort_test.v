module vtools

import os

fn test_sort_flags() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_sort_flags')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {
			// Cleanup is best effort; the assertions above are the evidence.
		}
	}
	file := os.join_path(dir, 'lines.txt')
	nums := os.join_path(dir, 'nums.txt')
	dupes := os.join_path(dir, 'dupes.txt')
	keydupes := os.join_path(dir, 'keydupes.txt')
	os.write_file(file, 'b\na\nc\n') or { panic(err) }
	os.write_file(nums, '10\n2\n-3\nx\n') or { panic(err) }
	os.write_file(dupes, 'b\na\nb\na\n') or { panic(err) }
	os.write_file(keydupes, '10 a\n10 b\n2 c\n') or { panic(err) }

	plain := sort_tool([file])
	assert plain.output == 'a\nb\nc\n'
	assert plain.exit_code == 0

	rev := sort_tool(['-r', file])
	assert rev.output == 'c\nb\na\n'

	by_number := sort_tool(['-n', nums])
	assert by_number.output == '-3\nx\n2\n10\n'

	rev_num := sort_tool(['-rn', nums])
	assert rev_num.output == '10\n2\nx\n-3\n'

	uniq := sort_tool(['-u', dupes])
	assert uniq.output == 'a\nb\n'

	uniq_num := sort_tool(['-nu', keydupes])
	assert uniq_num.output == '2 c\n10 a\n'
}

fn test_sort_errors() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_sort_errors')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {
			// Cleanup is best effort; the assertions above are the evidence.
		}
	}
	missing := os.join_path(dir, 'nope.txt')

	read_failed := sort_tool([missing])
	assert read_failed.output == 'sort: ${missing}: No such file or directory\n'
	assert read_failed.exit_code == 2

	bad_flag := sort_tool(['-z'])
	assert bad_flag.output == 'sort: unsupported option -z (install the real tool for full support)\n'
	assert bad_flag.exit_code == 2
}

fn test_sort_multiple_files_keep_line_boundaries() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_sort_boundaries')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	first := os.join_path(dir, 'first.txt')
	second := os.join_path(dir, 'second.txt')
	// The first file has no trailing newline; its last line must not merge
	// with the second file's first line.
	os.write_file(first, 'b') or { panic(err) }
	os.write_file(second, 'a\n') or { panic(err) }

	r := sort_tool([first, second])
	assert r.exit_code == 0
	assert r.output == 'a\nb\n'
}

fn test_sort_empty_input() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_sort_empty')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	empty := os.join_path(dir, 'empty.txt')
	os.write_file(empty, '') or { panic(err) }

	r := sort_tool([empty])
	assert r.exit_code == 0
	assert r.output == ''
}

fn test_sort_double_dash_and_crlf() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_sort_crlf')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'b\r\na\r\n') or { panic(err) }

	r := sort_tool(['--', file])
	assert r.exit_code == 0
	assert r.output == 'a\nb\n'
}

fn test_sort_directory_is_an_error() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_sort_dir')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	r := sort_tool([dir])
	assert r.exit_code == 2
	assert r.output == 'sort: ${dir}: Is a directory\n'
}

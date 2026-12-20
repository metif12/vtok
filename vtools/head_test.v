module vtools

import os

// head_test_dir creates a clean scratch directory for one test.
fn head_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_${name}')
	os.rmdir_all(dir) or {} // stale leftovers are best effort removed
	os.mkdir_all(dir) or { panic(err) }
	return dir
}

// head_test_cleanup removes a scratch directory. A leftover temp dir must not
// fail the test, so the removal error is deliberately ignored.
fn head_test_cleanup(dir string) {
	os.rmdir_all(dir) or {}
}

// head_test_stdin_usable reports whether reading stdin cannot block on a console.
fn head_test_stdin_usable() bool {
	return os.is_atty(0) == 0
}

fn test_head_default_ten_lines() {
	dir := head_test_dir('head_default')
	defer {
		head_test_cleanup(dir)
	}
	file := os.join_path(dir, 'many.txt')
	mut body := ''
	for i in 1 .. 13 {
		body += 'l${i}\n'
	}
	os.write_file(file, body) or { panic(err) }
	res := head([file])
	assert res.exit_code == 0
	assert res.output == 'l1\nl2\nl3\nl4\nl5\nl6\nl7\nl8\nl9\nl10\n'
}

fn test_head_n_and_short_form() {
	dir := head_test_dir('head_n')
	defer {
		head_test_cleanup(dir)
	}
	file := os.join_path(dir, 'abc.txt')
	os.write_file(file, 'a\nb\nc\n') or { panic(err) }
	short := head(['-2', file])
	long := head(['-n', '2', file])
	assert short.exit_code == 0
	assert short.output == 'a\nb\n'
	assert long.exit_code == 0
	assert long.output == 'a\nb\n'
}

fn test_head_zero_lines() {
	dir := head_test_dir('head_zero')
	defer {
		head_test_cleanup(dir)
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'a\nb\n') or { panic(err) }
	res := head(['-n', '0', file])
	assert res.exit_code == 0
	assert res.output == ''
}

fn test_head_keeps_unterminated_last_line() {
	dir := head_test_dir('head_unterminated')
	defer {
		head_test_cleanup(dir)
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'a\nb') or { panic(err) }
	res := head(['-n', '5', file])
	assert res.exit_code == 0
	assert res.output == 'a\nb'
}

fn test_head_multi_file_headers() {
	dir := head_test_dir('head_headers')
	defer {
		head_test_cleanup(dir)
	}
	first := os.join_path(dir, 'first.txt')
	second := os.join_path(dir, 'second.txt')
	os.write_file(first, 'a1\na2\n') or { panic(err) }
	os.write_file(second, 'b1\n') or { panic(err) }
	res := head([first, second])
	assert res.exit_code == 0
	assert res.output == '==> ${first} <==\na1\na2\n\n==> ${second} <==\nb1\n'
}

fn test_head_missing_file_continues_and_exits_one() {
	dir := head_test_dir('head_missing')
	defer {
		head_test_cleanup(dir)
	}
	good := os.join_path(dir, 'good.txt')
	os.write_file(good, 'good\n') or { panic(err) }
	missing := os.join_path(dir, 'missing.txt')
	res := head([missing, good])
	assert res.exit_code == 1
	assert res.output == "==> ${missing} <==\nhead: cannot open '${missing}' for reading: No such file or directory\n\n==> ${good} <==\ngood\n"
}

fn test_head_unsupported_flag_exits_two() {
	res := head(['-c', '1'])
	assert res.exit_code == 2
	assert res.output == 'head: unsupported option -c (install the real tool for full support)\n'
}

fn test_head_negative_count_unsupported() {
	res := head(['-n', '-3'])
	assert res.exit_code == 2
	assert res.output == 'head: unsupported option -3 (install the real tool for full support)\n'
}

fn test_head_dash_reads_stdin() {
	if !head_test_stdin_usable() {
		// A console stdin would block and input cannot be injected in-process.
		return
	}
	// -n 0 reads stdin but prints nothing, so the result does not depend on
	// whatever the test runner has on stdin.
	res := head(['-n', '0', '-'])
	assert res.exit_code == 0
	assert res.output == ''
}

fn test_head_attached_n() {
	dir := head_test_dir('head_attached_n')
	defer {
		head_test_cleanup(dir)
	}
	file := os.join_path(dir, 'abc.txt')
	os.write_file(file, 'a\nb\nc\n') or { panic(err) }
	res := head(['-n2', file])
	assert res.exit_code == 0
	assert res.output == 'a\nb\n'
}

fn test_head_double_dash_ends_options() {
	dir := head_test_dir('head_dashdash')
	defer {
		head_test_cleanup(dir)
	}
	file := os.join_path(dir, 'abc.txt')
	os.write_file(file, 'a\nb\n') or { panic(err) }
	assert head(['--', file]).output == head([file]).output
}

fn test_head_invalid_number() {
	res := head(['-n', 'x'])
	assert res.exit_code == 1
	assert res.output == "head: invalid number of lines: 'x'\n"
}

fn test_head_missing_n_argument() {
	res := head(['-n'])
	assert res.exit_code == 1
	assert res.output == 'head: option requires an argument -- n\n'
}

fn test_head_huge_count_is_rejected() {
	res := head(['-n', '99999999999999999999999999'])
	assert res.exit_code == 1
	assert res.output == "head: invalid number of lines: '99999999999999999999999999'\n"
}

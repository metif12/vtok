module vtools

import os

// tail_test_dir creates a clean scratch directory for one test.
fn tail_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_${name}')
	os.rmdir_all(dir) or {} // stale leftovers are best effort removed
	os.mkdir_all(dir) or { panic(err) }
	return dir
}

// tail_test_cleanup removes a scratch directory. A leftover temp dir must not
// fail the test, so the removal error is deliberately ignored.
fn tail_test_cleanup(dir string) {
	os.rmdir_all(dir) or {}
}

// tail_test_stdin_usable reports whether reading stdin cannot block on a console.
fn tail_test_stdin_usable() bool {
	return os.is_atty(0) == 0
}

fn test_tail_default_ten_lines() {
	dir := tail_test_dir('tail_default')
	defer {
		tail_test_cleanup(dir)
	}
	file := os.join_path(dir, 'many.txt')
	mut body := ''
	for i in 1 .. 13 {
		body += 'l${i}\n'
	}
	os.write_file(file, body) or { panic(err) }
	res := tail([file])
	assert res.exit_code == 0
	assert res.output == 'l3\nl4\nl5\nl6\nl7\nl8\nl9\nl10\nl11\nl12\n'
}

fn test_tail_n_and_short_form() {
	dir := tail_test_dir('tail_n')
	defer {
		tail_test_cleanup(dir)
	}
	file := os.join_path(dir, 'abc.txt')
	os.write_file(file, 'a\nb\nc\n') or { panic(err) }
	short := tail(['-2', file])
	long := tail(['-n', '2', file])
	assert short.exit_code == 0
	assert short.output == 'b\nc\n'
	assert long.exit_code == 0
	assert long.output == 'b\nc\n'
}

fn test_tail_zero_lines() {
	dir := tail_test_dir('tail_zero')
	defer {
		tail_test_cleanup(dir)
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'a\nb\n') or { panic(err) }
	res := tail(['-n', '0', file])
	assert res.exit_code == 0
	assert res.output == ''
}

fn test_tail_keeps_last_line_without_newline() {
	dir := tail_test_dir('tail_unterminated')
	defer {
		tail_test_cleanup(dir)
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'a\nb') or { panic(err) }
	one := tail(['-n', '1', file])
	all := tail(['-n', '2', file])
	assert one.exit_code == 0
	assert one.output == 'b'
	assert all.exit_code == 0
	assert all.output == 'a\nb'
}

fn test_tail_counts_trailing_empty_line() {
	dir := tail_test_dir('tail_empty_line')
	defer {
		tail_test_cleanup(dir)
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'a\nb\n\n') or { panic(err) }
	one := tail(['-n', '1', file])
	two := tail(['-n', '2', file])
	assert one.exit_code == 0
	assert one.output == '\n'
	assert two.exit_code == 0
	assert two.output == 'b\n\n'
}

fn test_tail_multi_file_headers() {
	dir := tail_test_dir('tail_headers')
	defer {
		tail_test_cleanup(dir)
	}
	first := os.join_path(dir, 'first.txt')
	second := os.join_path(dir, 'second.txt')
	os.write_file(first, 'a1\na2\n') or { panic(err) }
	os.write_file(second, 'b1\n') or { panic(err) }
	res := tail([first, second])
	assert res.exit_code == 0
	assert res.output == '==> ${first} <==\na1\na2\n\n==> ${second} <==\nb1\n'
}

fn test_tail_missing_file_continues_and_exits_one() {
	dir := tail_test_dir('tail_missing')
	defer {
		tail_test_cleanup(dir)
	}
	good := os.join_path(dir, 'good.txt')
	os.write_file(good, 'good\n') or { panic(err) }
	missing := os.join_path(dir, 'missing.txt')
	res := tail([missing, good])
	assert res.exit_code == 1
	assert res.output == "==> ${missing} <==\ntail: cannot open '${missing}' for reading: No such file or directory\n\n==> ${good} <==\ngood\n"
}

fn test_tail_follow_is_unsupported() {
	res := tail(['-f'])
	assert res.exit_code == 2
	assert res.output == 'tail: unsupported option -f (install the real tool for full support)\n'
}

fn test_tail_negative_count_unsupported() {
	res := tail(['-n', '-3'])
	assert res.exit_code == 2
	assert res.output == 'tail: unsupported option -3 (install the real tool for full support)\n'
}

fn test_tail_dash_reads_stdin() {
	if !tail_test_stdin_usable() {
		// A console stdin would block and input cannot be injected in-process.
		return
	}
	// -n 0 reads stdin but prints nothing, so the result does not depend on
	// whatever the test runner has on stdin.
	res := tail(['-n', '0', '-'])
	assert res.exit_code == 0
	assert res.output == ''
}

fn test_tail_attached_n() {
	dir := tail_test_dir('tail_attached_n')
	defer {
		tail_test_cleanup(dir)
	}
	file := os.join_path(dir, 'abc.txt')
	os.write_file(file, 'a\nb\nc\n') or { panic(err) }
	res := tail(['-n2', file])
	assert res.exit_code == 0
	assert res.output == 'b\nc\n'
}

fn test_tail_double_dash_ends_options() {
	dir := tail_test_dir('tail_dashdash')
	defer {
		tail_test_cleanup(dir)
	}
	file := os.join_path(dir, 'abc.txt')
	os.write_file(file, 'a\nb\n') or { panic(err) }
	assert tail(['--', file]).output == tail([file]).output
}

fn test_tail_invalid_number() {
	res := tail(['-n', 'x'])
	assert res.exit_code == 1
	assert res.output == "tail: invalid number of lines: 'x'\n"
}

fn test_tail_missing_n_argument() {
	res := tail(['-n'])
	assert res.exit_code == 1
	assert res.output == 'tail: option requires an argument -- n\n'
}

fn test_tail_huge_count_is_rejected() {
	res := tail(['-n', '99999999999999999999999999'])
	assert res.exit_code == 1
	assert res.output == "tail: invalid number of lines: '99999999999999999999999999'\n"
}

fn test_tail_empty_file_prints_nothing() {
	dir := tail_test_dir('tail_empty_file')
	defer {
		tail_test_cleanup(dir)
	}
	file := os.join_path(dir, 'empty.txt')
	os.write_file(file, '') or { panic(err) }
	res := tail([file])
	assert res.exit_code == 0
	assert res.output == ''
}

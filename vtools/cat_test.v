module vtools

import os

// cat_test_dir creates a clean scratch directory for one test.
fn cat_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_${name}')
	os.rmdir_all(dir) or {} // stale leftovers are best effort removed
	os.mkdir_all(dir) or { panic(err) }
	return dir
}

// cat_test_cleanup removes a scratch directory. A leftover temp dir must not
// fail the test, so the removal error is deliberately ignored.
fn cat_test_cleanup(dir string) {
	os.rmdir_all(dir) or {}
}

// cat_test_stdin_usable reports whether reading stdin cannot block on a console.
fn cat_test_stdin_usable() bool {
	return os.is_atty(0) == 0
}

fn test_cat_concatenates_files_in_order() {
	dir := cat_test_dir('cat_concat')
	defer {
		cat_test_cleanup(dir)
	}
	first := os.join_path(dir, 'first.txt')
	second := os.join_path(dir, 'second.txt')
	os.write_file(first, 'one\ntwo\n') or { panic(err) }
	os.write_file(second, 'three\n') or { panic(err) }
	res := cat([first, second])
	assert res.exit_code == 0
	assert res.output == 'one\ntwo\nthree\n'
}

fn test_cat_numbers_lines_across_files() {
	dir := cat_test_dir('cat_number')
	defer {
		cat_test_cleanup(dir)
	}
	first := os.join_path(dir, 'first.txt')
	second := os.join_path(dir, 'second.txt')
	os.write_file(first, 'alpha\r\nbeta') or { panic(err) }
	os.write_file(second, '\ngamma\n') or { panic(err) }
	res := cat(['-n', first, second])
	assert res.exit_code == 0
	assert res.output == '     1\talpha\r\n     2\tbeta\n     3\tgamma\n'
}

fn test_cat_missing_file_continues_and_exits_one() {
	dir := cat_test_dir('cat_missing')
	defer {
		cat_test_cleanup(dir)
	}
	good := os.join_path(dir, 'good.txt')
	os.write_file(good, 'kept\n') or { panic(err) }
	missing := os.join_path(dir, 'missing.txt')
	res := cat([missing, good])
	assert res.exit_code == 1
	assert res.output == 'cat: ${missing}: No such file or directory\nkept\n'
}

fn test_cat_unsupported_flag_exits_two() {
	res := cat(['-z'])
	assert res.exit_code == 2
	assert res.output == 'cat: unsupported option -z (install the real tool for full support)\n'
}

fn test_cat_dash_reads_stdin() {
	if !cat_test_stdin_usable() {
		// A console stdin would block and input cannot be injected in-process.
		return
	}
	res := cat(['-'])
	assert res.exit_code == 0
	assert res.output.contains('No such file') == false
}

fn test_cat_without_files_reads_stdin() {
	if !cat_test_stdin_usable() {
		return
	}
	res := cat([])
	assert res.exit_code == 0
	assert res.output.contains('No such file') == false
}

fn test_cat_double_dash_treats_options_as_files() {
	res := cat(['--', '-z'])
	assert res.exit_code == 1
	assert res.output == 'cat: -z: No such file or directory\n'
}

fn test_cat_directory_reports_is_a_directory() {
	dir := cat_test_dir('cat_dir')
	defer {
		cat_test_cleanup(dir)
	}
	res := cat([dir])
	assert res.exit_code == 1
	assert res.output == 'cat: ${dir}: Is a directory\n'
}

fn test_cat_numbers_empty_and_unterminated_lines() {
	dir := cat_test_dir('cat_number_edges')
	defer {
		cat_test_cleanup(dir)
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'a\n\nb') or { panic(err) }
	res := cat(['-n', file])
	assert res.exit_code == 0
	assert res.output == '     1\ta\n     2\t\n     3\tb'
}

fn test_cat_empty_file_prints_nothing() {
	dir := cat_test_dir('cat_empty')
	defer {
		cat_test_cleanup(dir)
	}
	file := os.join_path(dir, 'empty.txt')
	os.write_file(file, '') or { panic(err) }
	res := cat([file])
	assert res.exit_code == 0
	assert res.output == ''
}

module vtools

import os

fn test_grep_exit_codes() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_grep_codes')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {
			// Cleanup is best effort; the assertions above are the evidence.
		}
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'alpha\nbeta\ngamma\n') or { panic(err) }

	hit := grep(['beta', file])
	assert hit.output == 'beta\n'
	assert hit.exit_code == 0

	miss := grep(['delta', file])
	assert miss.output == ''
	assert miss.exit_code == 1

	missing := os.join_path(dir, 'nope.txt')
	failed := grep(['beta', missing])
	assert failed.output == 'grep: ${missing}: No such file or directory\n'
	assert failed.exit_code == 2
}

fn test_grep_flags() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_grep_flags')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {
			// Cleanup is best effort; the assertions above are the evidence.
		}
	}
	file := os.join_path(dir, 'flags.txt')
	other := os.join_path(dir, 'other.txt')
	os.write_file(file, 'Alpha\nbeta\nALPHA\nbeta two\n') or { panic(err) }
	os.write_file(other, 'beta other\n') or { panic(err) }

	icase := grep(['-i', 'alpha', file])
	assert icase.output == 'Alpha\nALPHA\n'
	assert icase.exit_code == 0

	numbered := grep(['-n', 'beta', file])
	assert numbered.output == '2:beta\n4:beta two\n'

	inverted := grep(['-v', 'beta', file])
	assert inverted.output == 'Alpha\nALPHA\n'

	counted := grep(['-c', 'beta', file])
	assert counted.output == '2\n'
	assert counted.exit_code == 0

	zero := grep(['-c', 'delta', file])
	assert zero.output == '0\n'
	assert zero.exit_code == 1

	multi := grep(['beta', file, other])
	assert multi.output == '${file}:beta\n${file}:beta two\n${other}:beta other\n'
	assert multi.exit_code == 0

	// Options after the pattern are still options, like GNU getopt.
	permuted := grep(['beta', file, '-n'])
	assert permuted.output == '2:beta\n4:beta two\n'
	assert permuted.exit_code == 0
}

fn test_grep_recursive_and_directory() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_grep_recursive')
	os.mkdir_all(os.join_path(dir, 'sub')) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {
			// Cleanup is best effort; the assertions above are the evidence.
		}
	}
	one := os.join_path(dir, 'sub', 'one.txt')
	two := os.join_path(dir, 'two.txt')
	os.write_file(one, 'match one\nskip\n') or { panic(err) }
	os.write_file(two, 'match two\n') or { panic(err) }

	recursive := grep(['-r', 'match', dir])
	assert recursive.output == '${one}:match one\n${two}:match two\n'
	assert recursive.exit_code == 0

	plain := grep(['match', dir])
	assert plain.output == 'grep: ${dir}: Is a directory\n'
	assert plain.exit_code == 2

	no_match := grep(['-r', 'absent', dir])
	assert no_match.output == ''
	assert no_match.exit_code == 1
}

fn test_grep_double_dash_and_literal_pattern() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_grep_dashdash')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, '-x one\n-x two\nplain\n') or { panic(err) }

	r := grep(['--', '-x', file])
	assert r.output == '-x one\n-x two\n'
	assert r.exit_code == 0
}

fn test_grep_empty_pattern_matches_every_line() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_grep_empty_pattern')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'a\n\nb\n') or { panic(err) }

	r := grep(['', file])
	assert r.output == 'a\n\nb\n'
	assert r.exit_code == 0
}

fn test_grep_invert_with_line_numbers() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_grep_invert')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	file := os.join_path(dir, 'a.txt')
	os.write_file(file, 'a\nb\nc\n') or { panic(err) }

	r := grep(['-n', '-v', 'b', file])
	assert r.output == '1:a\n3:c\n'
	assert r.exit_code == 0
}

fn test_grep_count_multiple_files_and_missing() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_grep_count')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	one := os.join_path(dir, 'one.txt')
	two := os.join_path(dir, 'two.txt')
	missing := os.join_path(dir, 'nope.txt')
	os.write_file(one, 'x\ny\nx\n') or { panic(err) }
	os.write_file(two, 'x\n') or { panic(err) }

	r := grep(['-c', 'x', one, two, missing])
	assert r.output == '${one}:2\n${two}:1\ngrep: ${missing}: No such file or directory\n'
	assert r.exit_code == 2
}

fn test_grep_unsupported_option() {
	r := grep(['-z', 'x'])
	assert r.exit_code == 2
	assert r.output == 'grep: unsupported option -z (install the real tool for full support)\n'
}

fn test_grep_usage_without_pattern() {
	r := grep([])
	assert r.exit_code == 2
	assert r.output == 'grep: usage: grep [-i] [-n] [-v] [-c] [-r] PATTERN [path...] (PATTERN is literal, not a regex)\n'
}

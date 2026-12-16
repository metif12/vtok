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

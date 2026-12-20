module vtools

import os

// find_fixture builds a small tree with files, a dot file and nested dirs.
fn find_fixture() string {
	base := os.join_path(os.vtmp_dir(), 'vtok_find_test_${os.getpid()}')
	// Best effort: the directory may not exist yet.
	os.rmdir_all(base) or {}
	os.mkdir_all(os.join_path(base, 'sub', 'deep')) or { panic(err) }
	os.write_file(os.join_path(base, 'a.txt'), 'a') or { panic(err) }
	os.write_file(os.join_path(base, 'b.md'), 'b') or { panic(err) }
	os.write_file(os.join_path(base, '.hidden.txt'), 'h') or { panic(err) }
	os.write_file(os.join_path(base, 'sub', 'c.txt'), 'c') or { panic(err) }
	os.write_file(os.join_path(base, 'sub', 'd.log'), 'd') or { panic(err) }
	os.write_file(os.join_path(base, 'sub', 'deep', 'e.txt'), 'e') or { panic(err) }
	return base
}

fn test_find_prints_start_path_and_whole_tree() {
	base := find_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := find([base])
	assert r.exit_code == 0
	expected := [
		base,
		os.join_path(base, '.hidden.txt'),
		os.join_path(base, 'a.txt'),
		os.join_path(base, 'b.md'),
		os.join_path(base, 'sub'),
		os.join_path(base, 'sub', 'c.txt'),
		os.join_path(base, 'sub', 'd.log'),
		os.join_path(base, 'sub', 'deep'),
		os.join_path(base, 'sub', 'deep', 'e.txt'),
	]
	assert r.output == expected.join('\n') + '\n'
}

fn test_find_name_star_wildcard() {
	base := find_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := find([base, '-name', '*.txt'])
	assert r.exit_code == 0
	expected := [
		os.join_path(base, '.hidden.txt'),
		os.join_path(base, 'a.txt'),
		os.join_path(base, 'sub', 'c.txt'),
		os.join_path(base, 'sub', 'deep', 'e.txt'),
	]
	assert r.output == expected.join('\n') + '\n'
}

fn test_find_name_question_wildcard() {
	base := find_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := find([base, '-name', '?.txt'])
	assert r.exit_code == 0
	expected := [
		os.join_path(base, 'a.txt'),
		os.join_path(base, 'sub', 'c.txt'),
		os.join_path(base, 'sub', 'deep', 'e.txt'),
	]
	assert r.output == expected.join('\n') + '\n'
}

fn test_find_type_directory() {
	base := find_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := find([base, '-type', 'd'])
	assert r.exit_code == 0
	expected := [base, os.join_path(base, 'sub'), os.join_path(base, 'sub', 'deep')]
	assert r.output == expected.join('\n') + '\n'
}

fn test_find_type_file() {
	base := find_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := find([base, '-type', 'f'])
	assert r.exit_code == 0
	expected := [
		os.join_path(base, '.hidden.txt'),
		os.join_path(base, 'a.txt'),
		os.join_path(base, 'b.md'),
		os.join_path(base, 'sub', 'c.txt'),
		os.join_path(base, 'sub', 'd.log'),
		os.join_path(base, 'sub', 'deep', 'e.txt'),
	]
	assert r.output == expected.join('\n') + '\n'
}

fn test_find_predicates_in_any_order() {
	base := find_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := find([base, '-type', 'f', '-name', '*.md'])
	assert r.exit_code == 0
	assert r.output == os.join_path(base, 'b.md') + '\n'
}

fn test_find_missing_path_exits_1() {
	r := find(['vtok_find_no_such_path'])
	assert r.exit_code == 1
	assert r.output == "find: 'vtok_find_no_such_path': No such file or directory\n"
}

fn test_find_unsupported_argument_exits_2() {
	r := find(['-iname', 'x'])
	assert r.exit_code == 2
	assert r.output == 'find: unsupported argument -iname (this builtin supports [path] [-name PATTERN] [-type f|d])\n'
}

fn test_find_extra_path_exits_2() {
	base := find_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := find([base, base])
	assert r.exit_code == 2
	assert r.output == 'find: unsupported argument ${base} (this builtin supports [path] [-name PATTERN] [-type f|d])\n'
}

fn test_find_bad_type_exits_2() {
	r := find(['-type', 'l'])
	assert r.exit_code == 2
	assert r.output == "find: unknown argument to -type: 'l'\n"
}

fn test_find_double_dash_ends_options() {
	base := find_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	assert find(['--', base]).output == find([base]).output
}

fn test_find_missing_name_argument() {
	r := find(['-name'])
	assert r.exit_code == 2
	assert r.output == "find: missing argument to '-name'\n"
}

fn test_find_file_start_path() {
	base := find_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	file := os.join_path(base, 'a.txt')
	r := find([file])
	assert r.exit_code == 0
	assert r.output == '${file}\n'
}

fn test_find_glob_long_text_is_safe() {
	long := 'x'.repeat(200000)
	assert find_glob('*needle', long + 'needle')
	assert !find_glob('*needle', long)
	assert find_glob('*' + '?'.repeat(10), long)
	assert find_glob('', '')
	assert !find_glob('', 'x')
}

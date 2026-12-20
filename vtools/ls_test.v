module vtools

import os

// ls_fixture builds a small tree: a.txt, b.txt, .hidden and sub/c.txt.
fn ls_fixture() string {
	base := os.join_path(os.vtmp_dir(), 'vtok_ls_test_${os.getpid()}')
	// Best effort: the directory may not exist yet.
	os.rmdir_all(base) or {}
	os.mkdir_all(os.join_path(base, 'sub')) or { panic(err) }
	os.write_file(os.join_path(base, 'b.txt'), 'bb') or { panic(err) }
	os.write_file(os.join_path(base, 'a.txt'), 'abc') or { panic(err) }
	os.write_file(os.join_path(base, '.hidden'), 'h') or { panic(err) }
	os.write_file(os.join_path(base, 'sub', 'c.txt'), 'c') or { panic(err) }
	return base
}

fn test_ls_hides_dot_entries_by_default() {
	base := ls_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := ls([base])
	assert r.exit_code == 0
	assert r.output == 'a.txt\nb.txt\nsub\n'
}

fn test_ls_all_includes_dot_entries() {
	base := ls_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := ls(['-a', base])
	assert r.exit_code == 0
	assert r.output == '.hidden\na.txt\nb.txt\nsub\n'
}

fn test_ls_dash_one_is_the_default_format() {
	base := ls_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	plain := ls([base])
	explicit := ls(['-1', base])
	assert explicit.exit_code == 0
	assert explicit.output == plain.output
}

fn test_ls_long_format_is_simplified() {
	base := ls_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	file := os.join_path(base, 'a.txt')
	r := ls(['-l', file])
	assert r.exit_code == 0
	lines := split_lines(r.output)
	assert lines.len == 1
	assert lines[0].starts_with('-')
	assert lines[0].ends_with(file)
	assert lines[0].contains(' 3 ')
}

fn test_ls_long_format_marks_directories() {
	base := ls_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	r := ls(['-l', base])
	assert r.exit_code == 0
	// .hidden is excluded without -a, so a.txt, b.txt and sub remain.
	lines := split_lines(r.output)
	assert lines.len == 3
	mut sub_line := ''
	for line in lines {
		if line.ends_with(' sub') {
			sub_line = line
		}
	}
	assert sub_line.starts_with('d')
}

fn test_ls_missing_path_exits_2() {
	r := ls(['vtok_ls_no_such_path'])
	assert r.exit_code == 2
	assert r.output == "ls: cannot access 'vtok_ls_no_such_path': No such file or directory\n"
}

fn test_ls_unknown_flag_exits_2() {
	r := ls(['-z'])
	assert r.exit_code == 2
	assert r.output == "ls: unsupported flag '-z' (this builtin supports [-a] [-1] [-l] [path...])\n"
}

fn test_ls_multiple_operands_header_directories() {
	base := ls_fixture()
	defer {
		// Best-effort cleanup; a leftover temp dir must not fail the test.
		os.rmdir_all(base) or {}
	}
	file := os.join_path(base, 'a.txt')
	r := ls([file, base])
	assert r.exit_code == 0
	assert r.output == '${file}\n${base}:\na.txt\nb.txt\nsub\n'
}

fn test_ls_double_dash_ends_options() {
	base := ls_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	assert ls(['--', base]).output == ls([base]).output
}

fn test_ls_file_operand_prints_itself() {
	base := ls_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	file := os.join_path(base, 'a.txt')
	r := ls([file])
	assert r.exit_code == 0
	assert r.output == '${file}\n'
}

fn test_ls_empty_directory_prints_nothing() {
	base := os.join_path(os.vtmp_dir(), 'vtok_ls_empty_${os.getpid()}')
	os.rmdir_all(base) or {}
	os.mkdir_all(base) or { panic(err) }
	defer {
		os.rmdir_all(base) or {}
	}
	r := ls([base])
	assert r.exit_code == 0
	assert r.output == ''
}

fn test_ls_combined_flags() {
	base := ls_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	r := ls(['-la', base])
	assert r.exit_code == 0
	assert r.output.contains('.hidden')
	assert r.output.contains('a.txt')
	assert r.output.contains(' sub')
}

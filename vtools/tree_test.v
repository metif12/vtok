module vtools

import os

// tree_fixture builds a tree with files, nested dirs and a dot file.
fn tree_fixture() string {
	base := os.join_path(os.vtmp_dir(), 'vtok_tree_test_${os.getpid()}')
	os.rmdir_all(base) or {}
	os.mkdir_all(os.join_path(base, 'sub')) or { panic(err) }
	os.mkdir_all(os.join_path(base, 'visible')) or { panic(err) }
	os.write_file(os.join_path(base, 'a.txt'), 'a') or { panic(err) }
	os.write_file(os.join_path(base, 'b.txt'), 'b') or { panic(err) }
	os.write_file(os.join_path(base, '.hidden'), 'h') or { panic(err) }
	os.write_file(os.join_path(base, 'sub', 'c.txt'), 'c') or { panic(err) }
	os.write_file(os.join_path(base, 'visible', 'd.txt'), 'd') or { panic(err) }
	return base
}

fn test_tree_default_layout() {
	base := tree_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	r := tree([base])
	assert r.exit_code == 0
	expected := [
		base,
		'├── a.txt',
		'├── b.txt',
		'├── sub',
		'│   └── c.txt',
		'└── visible',
		'    └── d.txt',
		'',
		'2 directories, 4 files',
	].join('\n') + '\n'
	assert r.output == expected
}

fn test_tree_all_shows_dot_entries() {
	base := tree_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	r := tree(['-a', base])
	assert r.exit_code == 0
	assert r.output.contains('├── .hidden')
	assert r.output.contains('2 directories, 5 files')
}

fn test_tree_depth_limit() {
	base := tree_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	r := tree(['-L', '1', base])
	assert r.exit_code == 0
	assert r.output.contains('├── sub')
	assert !r.output.contains('c.txt')
	assert r.output.contains('2 directories, 2 files')
}

fn test_tree_missing_path_exits_one() {
	r := tree(['vtok_tree_no_such_path'])
	assert r.exit_code == 1
	assert r.output == 'tree: vtok_tree_no_such_path: No such file or directory\n'
}

fn test_tree_unsupported_flag_exits_two() {
	r := tree(['-z'])
	assert r.exit_code == 2
	assert r.output == "tree: unsupported flag '-z' (this builtin supports [-a] [-L depth] [path])\n"
}

fn test_tree_file_operand() {
	base := tree_fixture()
	defer {
		os.rmdir_all(base) or {}
	}
	file := os.join_path(base, 'a.txt')
	r := tree([file])
	assert r.exit_code == 0
	assert r.output.contains(file)
	assert r.output.contains('0 directories, 1 file')
}

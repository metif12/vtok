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

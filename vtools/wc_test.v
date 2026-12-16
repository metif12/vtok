module vtools

import os

fn test_wc_default_and_flags() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_wc_flags')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {
			// Cleanup is best effort; the assertions above are the evidence.
		}
	}
	a := os.join_path(dir, 'a.txt')
	b := os.join_path(dir, 'b.txt')
	os.write_file(a, 'aa bb\n') or { panic(err) }
	os.write_file(b, 'cc\n') or { panic(err) }

	all := wc([a])
	assert all.output == '1 2 6 ${a}\n'
	assert all.exit_code == 0

	lines := wc(['-l', a])
	assert lines.output == '1 ${a}\n'

	words := wc(['-w', a])
	assert words.output == '2 ${a}\n'

	bytes := wc(['-c', a])
	assert bytes.output == '6 ${a}\n'

	combined := wc(['-wl', a])
	assert combined.output == '1 2 ${a}\n'

	total := wc([a, b])
	assert total.output == '1 2 6 ${a}\n1 1 3 ${b}\n2 3 9 total\n'
	assert total.exit_code == 0
}

fn test_wc_missing_file() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_vtools_wc_missing')
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {
			// Cleanup is best effort; the assertions above are the evidence.
		}
	}
	a := os.join_path(dir, 'a.txt')
	os.write_file(a, 'aa bb\n') or { panic(err) }
	missing := os.join_path(dir, 'nope.txt')

	one := wc([missing])
	assert one.output == 'wc: ${missing}: No such file or directory\n'
	assert one.exit_code == 1

	mixed := wc([missing, a])
	assert mixed.output == 'wc: ${missing}: No such file or directory\n1 2 6 ${a}\n1 2 6 total\n'
	assert mixed.exit_code == 1
}

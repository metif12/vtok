module runner

fn test_capture_keeps_everything_within_the_budget() {
	mut c := new_capture(100, 100)
	for line in ['a', 'b', ''] {
		c.add(line)
	}
	assert c.text() == 'a\nb\n'
}

fn test_capture_drops_the_middle_not_the_ends() {
	mut c := new_capture(10, 10)
	for line in ['one', 'two', 'three', 'four', 'five'] {
		c.add(line)
	}
	text := c.text()
	lines := text.split_into_lines()
	assert lines[0] == 'one'
	assert lines[lines.len - 1] == 'five'
	assert text.contains('line dropped by vtok')
	assert !text.contains('three')
}

fn test_capture_marker_counts_the_dropped_lines() {
	mut c := new_capture(4, 4)
	for line in ['a', 'b', 'c', 'd', 'e'] {
		c.add(line)
	}
	// head keeps a and b; the tail buffer trims to d and e, so exactly c is
	// dropped and the marker says so in the singular.
	assert c.text() == 'a\nb\n... [1 line dropped by vtok: output exceeded the capture limit]\nd\ne'
}

fn test_capture_one_huge_line_still_stays() {
	mut c := new_capture(4, 4)
	long := 'x'.repeat(1000)
	c.add(long)
	assert c.text() == long
}

fn test_run_captures_normal_output() {
	$if windows {
		res := run(['cmd', '/c', 'echo hi'])!
		assert res.output == 'hi\n'
		assert res.exit_code == 0
	} $else {
		res := run(['sh', '-c', 'echo hi'])!
		assert res.output == 'hi\n'
		assert res.exit_code == 0
	}
}

module filter

fn test_generic_leaves_short_output_alone() {
	mut raw := ''
	for i in 1 .. 10 {
		raw += 'line ${i}\n'
	}
	assert compress_generic(raw, 'cmd') == raw
	assert compress_generic('', 'cmd') == ''
}

fn test_generic_strips_ansi_and_carriage_returns() {
	mut lines := []string{}
	for i in 0 .. 60 {
		lines << '\x1b[31mline ${i}\x1b[0m'
	}
	raw := lines.join('\n')
	got := compress_generic(raw, 'colorful')
	assert !got.contains('\x1b')
	assert got.contains('line 0')
}

fn test_generic_collapses_repeated_lines() {
	raw := 'same line\n'.repeat(80)
	got := compress_generic(raw, 'repeat')
	assert got.contains('same line (x80)')
	assert got.len < raw.len
}

fn test_generic_keeps_a_middle_error() {
	mut lines := []string{}
	for i in 0 .. 200 {
		lines << 'line ${i}'
	}
	lines[132] = 'error: boom'
	raw := lines.join('\n')
	got := compress_generic(raw, 'build')
	assert got.contains('error: boom')
	assert got.contains('lines hidden, run vtok bypass build for the full output')
	assert !got.contains('line 131')
}

fn test_generic_caps_a_long_line() {
	mut lines := []string{}
	lines << 'x'.repeat(1000)
	for i in 0 .. 50 {
		lines << 'line ${i}'
	}
	got := compress_generic(lines.join('\n'), 'long')
	assert got.contains('x'.repeat(400) + '...')
	assert !got.contains('x'.repeat(401))
}

fn test_generic_progress_line_keeps_the_final_state() {
	mut lines := []string{}
	lines << '10%\r50%\r100%'
	for i in 0 .. 200 {
		lines << 'line ${i}'
	}
	got := compress_generic(lines.join('\n'), 'progress')
	assert got.contains('100%')
	assert !got.contains('10%'), got
}

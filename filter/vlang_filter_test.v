module filter

import os

// fixture reads one captured V output fixture next to this test file.
fn fixture(name string) string {
	path := os.join_path(os.dir(@FILE), 'fixtures', 'vlang', name)
	return os.read_file(path) or { panic('cannot read ${path}: ${err}') }
}

// join_lines turns an expected line list into text with a final newline.
fn join_lines(lines []string) string {
	return lines.join('\n') + '\n'
}

// filter_argv returns the argv a filter's golden fixture was captured with.
fn filter_argv(f Filter) []string {
	return match f.label() {
		'v-build' { ['v', 'build'] }
		'v-vet' { ['v', 'vet'] }
		'v-fmt' { ['v', 'fmt'] }
		else { ['v', 'test'] }
	}
}

// assert_compress checks one filter result against its exact golden text.
fn assert_compress(f Filter, raw string, expected string) {
	out := f.compress(raw, filter_argv(f)) or { panic('${f.label()} refused: ${err}') }
	assert out == expected, '${f.label()} mismatch:\n--- got ---\n${out}\n--- want ---\n${expected}'
}

fn test_v_test_matches_only_test() {
	f := VTestFilter{}
	assert f.matches(['v', 'test'])
	assert f.matches(['v', 'test', 'filter'])
	assert f.matches(['v', '-stats', 'test', '.'])
	assert f.matches(['v.exe', 'test'])
	assert !f.matches(['v'])
	assert !f.matches(['v', 'build'])
	assert !f.matches(['v', 'run', 'test'])
	assert !f.matches(['git', 'status'])
}

fn test_v_build_matches_build_and_check() {
	f := VBuildFilter{}
	assert f.matches(['v', 'build'])
	assert f.matches(['v', 'build', '.'])
	assert f.matches(['v', '-check', 'main.v'])
	assert f.matches(['v', 'check', 'main.v'])
	assert !f.matches(['v', 'test'])
	assert !f.matches(['v', 'fmt', '-verify', 'main.v'])
}

fn test_v_vet_matches_only_vet() {
	f := VVetFilter{}
	assert f.matches(['v', 'vet'])
	assert f.matches(['v', 'vet', 'filter'])
	assert f.matches(['v', '-stats', 'vet', '.'])
	assert !f.matches(['v', 'test'])
	assert !f.matches(['v', 'run', 'vet'])
}

fn test_v_fmt_matches_only_verify_or_write() {
	f := VFmtFilter{}
	assert f.matches(['v', 'fmt', '-verify', 'main.v'])
	assert f.matches(['v', 'fmt', '-w', 'main.v'])
	assert !f.matches(['v', 'fmt', 'main.v'])
	assert !f.matches(['v', 'fmt'])
}

fn test_v_test_passing_run_collapses() {
	raw := fixture('test_pass.txt')
	expected := join_lines([
		'Summary for all V _test.v files: 4 passed, 4 total. Elapsed time: 3269 ms, on 1 job. Comptime: 2921 ms. Runtime: 310 ms.',
		'... [9 lines hidden, run vtok bypass v test for the full output]',
	])
	assert_compress(VTestFilter{}, raw, expected)
}

fn test_v_test_single_file_collapses() {
	raw := fixture('test_single.txt')
	expected := join_lines([
		'Summary for all V _test.v files: 1 passed, 1 total. Elapsed time: 1016 ms, on 1 job. Comptime: 921 ms. Runtime: 61 ms.',
		'... [3 lines hidden, run vtok bypass v test for the full output]',
	])
	assert_compress(VTestFilter{}, raw, expected)
}

fn test_v_test_failure_keeps_details() {
	raw := fixture('test_fail.txt')
	expected := join_lines([
		'FAIL    75.051 ms [project]/failing/math_test.v',
		'[project]/failing\\math_test.v:8: fn test_add_fail',
		'   > assert add(1, 2) == 4',
		'     Left value (len: 1): `3`',
		'    Right value (len: 1): `4`',
		'',
		'[project]/failing\\math_test.v:12: fn test_add_msg',
		'   > assert add(2, 2) == 5',
		'     Left value (len: 1): `4`',
		'    Right value (len: 1): `5`',
		'To reproduce just failure 1 run:    [v]/v.exe [project]/failing\\math_test.v',
		'Summary for all V _test.v files: 1 failed, 1 total. Elapsed time: 1008 ms, on 1 job. Comptime: 898 ms. Runtime: 74 ms.',
		'... [2 lines hidden, run vtok bypass v test for the full output]',
	])
	assert_compress(VTestFilter{}, raw, expected)
}

fn test_v_test_compile_error_collapses_duplicate_block() {
	raw := fixture('test_compile_err.txt')
	expected := join_lines([
		'broken_test.v:5:1: error: invalid expression: unexpected token `}`',
		'    3 | fn test_broken() {',
		'    4 |     assert 1 ==',
		'    5 | }',
		'      | ^',
		'FAIL     0.000 ms [project]/test_compile_err/broken_test.v',
		'>> compilation failed:',
		'To reproduce just failure 1 run:    [v]/v.exe [project]/test_compile_err\\broken_test.v',
		'Summary for all V _test.v files: 1 failed, 1 total. Elapsed time: 1086 ms, on 1 job. Comptime: 954 ms. Runtime: 0 ms.',
		'... [10 lines hidden, run vtok bypass v test for the full output]',
	])
	assert_compress(VTestFilter{}, raw, expected)
}

fn test_v_test_mixed_keeps_only_failures() {
	raw := fixture('test_mixed.txt')
	expected := join_lines([
		'FAIL  [2/2] C: 637.555 ms, R:    63.395 ms [project]/mixed/b_test.v',
		'[project]/mixed\\b_test.v:4: fn test_b',
		'   > assert 2 == 3',
		'     Left value (len: 1): `2`',
		'    Right value (len: 1): `3`',
		'To reproduce just failure 1 run:    [v]/v.exe [project]/mixed\\b_test.v',
		'Summary for all V _test.v files: 1 failed, 1 passed, 2 total. Elapsed time: 1782 ms, on 1 job. Comptime: 1614 ms. Runtime: 132 ms.',
		'... [6 lines hidden, run vtok bypass v test for the full output]',
	])
	assert_compress(VTestFilter{}, raw, expected)
}

fn test_v_build_keeps_first_snippet_per_file() {
	raw := fixture('build_err.txt')
	expected := join_lines([
		'broken.v:4:7: error: unknown function: undefined_function',
		'    2 | ',
		'    3 | fn main() {',
		'    4 |     x := undefined_function(1)',
		'      |          ~~~~~~~~~~~~~~~~~~~~~',
		'    5 |     println(x)',
		'    6 | }',
		'broken.v:4:4: error: assignment mismatch: 1 variable but `undefined_function()` returns 0 values',
		'broken.v:5:2: error: `println` can not print void expressions',
		'... [12 lines hidden, run vtok bypass v build for the full output]',
	])
	assert_compress(VBuildFilter{}, raw, expected)
}

fn test_v_check_shares_the_build_filter() {
	// `v -check` prints the same compiler output as `v build`.
	raw := fixture('build_err.txt')
	f := VBuildFilter{}
	assert f.matches(['v', '-check', 'broken.v'])
	out := f.compress(raw, ['v', '-check', 'broken.v']) or { panic('${err}') }
	assert out.contains('broken.v:4:7: error: unknown function: undefined_function')
	assert out.len < raw.len
}

fn test_v_vet_diagnostics_pass_through() {
	raw := fixture('vet.txt')
	assert_compress(VVetFilter{}, raw, raw)
}

fn test_v_vet_multi_keeps_every_diagnostic() {
	raw := fixture('vet_multi.txt')
	assert_compress(VVetFilter{}, raw, raw)
}

fn test_v_vet_verbose_collapses_progress() {
	raw := fixture('vet_verbose.txt')
	expected := join_lines([
		'.\\doc.v:3: warning: Function documentation seems to be missing for "pub fn sub(a int, b int) int".',
		'.\\trail.v:4: error: Looks like you have trailing whitespace.',
		'... [3 lines hidden, run vtok bypass v vet for the full output]',
	])
	assert_compress(VVetFilter{}, raw, expected)
}

fn test_v_vet_dedupes_repeated_diagnostic() {
	raw := 'a.v:3: warning: same\na.v:3: warning: same\n'
	expected := join_lines([
		'a.v:3: warning: same',
		'... [1 line hidden, run vtok bypass v vet for the full output]',
	])
	// The marker is a footer: it follows the one kept line.
	assert_compress(VVetFilter{}, raw, expected)
}

fn test_v_fmt_verify_passes_short_reports_through() {
	raw := fixture('fmt_verify.txt')
	assert_compress(VFmtFilter{}, raw, raw)
}

fn test_v_fmt_write_passes_through() {
	raw := fixture('fmt_write.txt')
	assert_compress(VFmtFilter{}, raw, raw)
}

fn test_v_fmt_caps_long_path_lists() {
	mut raw := ''
	for i in 0 .. 25 {
		raw += "file_${i}.v is not vfmt'ed\n"
	}
	raw += 'Encountered a total of: 25 formatting errors.\n'
	out := VFmtFilter{}.compress(raw, ['v', 'fmt']) or { panic('${err}') }
	lines := vlang_lines(out)
	assert lines.len == 22
	assert lines[0] == "file_0.v is not vfmt'ed"
	assert lines[19] == "file_19.v is not vfmt'ed"
	assert lines[20] == 'Encountered a total of: 25 formatting errors.'
	assert lines[21] == '... [5 lines hidden, run vtok bypass v fmt for the full output]'
}

fn test_guard_selects_the_v_test_filter() {
	raw := fixture('test_pass.txt')
	res := compress(['v', 'test', '.'], raw)
	assert res.applied
	assert res.label == 'v-test'
	assert res.text.len < raw.len
}

fn test_guard_passes_other_commands_through() {
	raw := fixture('test_pass.txt')
	res := compress(['git', 'status'], raw)
	assert !res.applied
	assert res.label == 'passthrough'
	assert res.text == raw
}

fn test_garbage_passes_through_every_filter() {
	garbage := 'some unrelated tool output\nsecond line\n'
	mut fs := []Filter{}
	fs << VTestFilter{}
	fs << VBuildFilter{}
	fs << VVetFilter{}
	fs << VFmtFilter{}
	for f in fs {
		out := f.compress(garbage, ['v', 'test']) or { panic('${f.label()} refused: ${err}') }
		assert out == garbage, '${f.label()} changed garbage input'
	}
}

fn test_empty_input_stays_empty() {
	mut fs := []Filter{}
	fs << VTestFilter{}
	fs << VBuildFilter{}
	fs << VVetFilter{}
	fs << VFmtFilter{}
	for f in fs {
		out := f.compress('', ['v', 'test']) or { panic('${f.label()} refused: ${err}') }
		assert out == ''
	}
}

fn test_compressing_output_is_smaller() {
	raw := fixture('test_pass.txt')
	out := VTestFilter{}.compress(raw, ['v', 'test']) or { panic('${err}') }
	assert out.len < raw.len
	assert out.contains('Summary for all V _test.v files:')
}

fn test_non_empty_input_never_returns_empty() {
	raw := fixture('test_single.txt')
	out := VTestFilter{}.compress(raw, ['v', 'test']) or { panic('${err}') }
	assert out != ''
}

fn test_ok_only_without_summary_is_left_alone() {
	raw := 'OK   1 ms a_test.v\n'
	out := VTestFilter{}.compress(raw, ['v', 'test']) or { panic('${err}') }
	assert out == raw
}

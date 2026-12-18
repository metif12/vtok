module filter

// vlang_fmt_path_cap limits how many file paths one fmt report lists before
// the rest are collapsed; `vtok bypass` still has the full list.
const vlang_fmt_path_cap = 20

// vlang_filters returns the filters for the V toolchain, most specific first.
fn vlang_filters() []Filter {
	mut fs := []Filter{}
	fs << VTestFilter{}
	fs << VBuildFilter{}
	fs << VVetFilter{}
	fs << VFmtFilter{}
	return fs
}

// VlangCut collects kept lines, counts hidden ones and appends one marker.
struct VlangCut {
mut:
	lines  []string
	hidden int
	hint   string
}

// keep appends line.
fn (mut c VlangCut) keep(line string) {
	c.lines << line
}

// hide counts one line as hidden.
fn (mut c VlangCut) hide() {
	c.hidden++
}

// finish appends the marker for all hidden lines and returns the result.
fn (mut c VlangCut) finish() []string {
	if c.hidden > 0 {
		noun := if c.hidden == 1 { 'line' } else { 'lines' }
		c.lines << '... [${c.hidden} ${noun} hidden, run vtok bypass ${c.hint} for the full output]'
		c.hidden = 0
	}
	return c.lines
}

// vlang_lines splits raw into lines, dropping the empty tail a final newline
// leaves behind; vlang_join puts that newline back.
fn vlang_lines(raw string) []string {
	lines := raw.split_into_lines()
	if lines.len > 0 && lines[lines.len - 1] == '' {
		last := lines.len - 1
		return lines[..last]
	}
	return lines
}

// vlang_join rebuilds text from lines, preserving raw's trailing newline.
fn vlang_join(lines []string, raw string) string {
	mut text := lines.join('\n')
	if raw.ends_with('\n') && text != '' {
		text += '\n'
	}
	return text
}

// vlang_subcommand returns the first non-flag argument after argv[0].
fn vlang_subcommand(argv []string) string {
	for i in 1 .. argv.len {
		if !argv[i].starts_with('-') {
			return argv[i]
		}
	}
	return ''
}

// vlang_has_flag reports whether flag appears after argv[0].
fn vlang_has_flag(argv []string, flag string) bool {
	for i in 1 .. argv.len {
		if argv[i] == flag {
			return true
		}
	}
	return false
}

// vlang_is_separator reports whether line is a ruler of dashes.
fn vlang_is_separator(line string) bool {
	return line.len >= 10 && line.starts_with('-') && line.trim('-') == ''
}

// vlang_is_test_header reports whether line opens a `v test` run.
fn vlang_is_test_header(line string) bool {
	return line.starts_with('---- Testing...')
}

// vlang_is_test_ok reports whether line is a passing test file progress line.
fn vlang_is_test_ok(line string) bool {
	return line.starts_with('OK ') || line == 'OK'
}

// vlang_is_test_fail reports whether line is a failing test file progress line.
fn vlang_is_test_fail(line string) bool {
	return line.starts_with('FAIL ') || line.starts_with('FAIL\t') || line == 'FAIL'
}

// vlang_is_test_summary reports whether line is the final test summary.
fn vlang_is_test_summary(line string) bool {
	return line.starts_with('Summary for all V _test.v files:')
}

// vlang_is_test_reproduce reports whether line shows how to rerun a failure.
fn vlang_is_test_reproduce(line string) bool {
	return line.starts_with('To reproduce ')
}

// vlang_is_multi_path_noise reports whether line is the harmless multi-file
// probe message `v test` emits before it still runs every test file.
fn vlang_is_multi_path_noise(line string) bool {
	return line.starts_with('multiple input paths are not supported:')
}

// vlang_is_compiler_header reports whether line introduces compiler output.
fn vlang_is_compiler_header(line string) bool {
	return line == 'Compiler output from the default V compiler:'
}

// vlang_is_diag_start reports whether line opens an error or warning block.
fn vlang_is_diag_start(line string) bool {
	return line.contains(': error:') || line.contains(': warning:')
}

// vlang_is_snippet_line reports whether line belongs to a source snippet that
// V prints under a diagnostic.
fn vlang_is_snippet_line(line string) bool {
	if line == '' {
		return false
	}
	return (line[0] == ` ` || line[0] == `\t`) && line.contains('|')
}

// vlang_diag_file returns the source file a diagnostic line points at, or ''.
fn vlang_diag_file(line string) string {
	idx := line.index('.v:') or { return '' }
	end := idx + 2
	return line[..end]
}

// vlang_is_vet_diag reports whether line is one `v vet` diagnostic.
fn vlang_is_vet_diag(line string) bool {
	return line.contains(': warning:') || line.contains(': error:') || line.contains(': notice:')
}

// vlang_is_fmt_path_line reports whether line is one file `v fmt` reports.
fn vlang_is_fmt_path_line(line string) bool {
	return line.ends_with(" is not vfmt'ed") || line.starts_with('Reformatted file: ')
}

// vlang_is_fmt_total reports whether line is the final `v fmt -verify` count.
fn vlang_is_fmt_total(line string) bool {
	return line.starts_with('Encountered a total of:')
}

// VTestFilter compresses `v test` output: failures stay, passing files collapse.
pub struct VTestFilter {}

// label returns the short filter name recorded in stats.
pub fn (f VTestFilter) label() string {
	return 'v-test'
}

// matches reports whether argv runs `v test`.
pub fn (f VTestFilter) matches(argv []string) bool {
	return command_name(argv) == 'v' && vlang_subcommand(argv) == 'test'
}

// compress keeps failures, compiler errors and the summary, and collapses
// passing files, headers and duplicated compiler blocks.
pub fn (f VTestFilter) compress(raw string, argv []string) !string {
	if raw == '' {
		return raw
	}
	mut c := VlangCut{
		hint: command_text(argv)
	}
	mut seen_diag := map[string]bool{}
	mut last_file := ''
	mut in_block := false
	mut hide_block := false
	mut recognized := false
	for line in vlang_lines(raw) {
		if vlang_is_diag_start(line) {
			recognized = true
			in_block = true
			if line in seen_diag {
				hide_block = true
				c.hide()
				continue
			}
			seen_diag[line] = true
			file := vlang_diag_file(line)
			hide_block = file != '' && file == last_file
			if file != '' {
				last_file = file
			}
			c.keep(line)
			continue
		}
		if in_block {
			if vlang_is_snippet_line(line) || line == '' {
				if hide_block {
					c.hide()
				} else {
					c.keep(line)
				}
				continue
			}
			in_block = false
			hide_block = false
		}
		if vlang_is_test_summary(line) || vlang_is_test_reproduce(line) || vlang_is_test_fail(line) {
			recognized = true
			c.keep(line)
			continue
		}
		if vlang_is_test_header(line) || vlang_is_separator(line) || vlang_is_test_ok(line)
			|| vlang_is_multi_path_noise(line) || vlang_is_compiler_header(line) {
			c.hide()
			continue
		}
		c.keep(line)
	}
	if !recognized {
		return raw
	}
	return vlang_join(c.finish(), raw)
}

// VBuildFilter compresses `v build`, `v check` and `v -check` output.
pub struct VBuildFilter {}

// label returns the short filter name recorded in stats.
pub fn (f VBuildFilter) label() string {
	return 'v-build'
}

// matches reports whether argv builds or type-checks V code.
pub fn (f VBuildFilter) matches(argv []string) bool {
	if command_name(argv) != 'v' {
		return false
	}
	sub := vlang_subcommand(argv)
	return sub == 'build' || sub == 'check' || vlang_has_flag(argv, '-check')
}

// compress keeps every diagnostic and the first source snippet per file, and
// collapses headers and repeated snippets.
pub fn (f VBuildFilter) compress(raw string, argv []string) !string {
	if raw == '' {
		return raw
	}
	mut c := VlangCut{
		hint: command_text(argv)
	}
	mut seen_diag := map[string]bool{}
	mut last_file := ''
	mut in_block := false
	mut hide_block := false
	mut recognized := false
	for line in vlang_lines(raw) {
		if vlang_is_diag_start(line) {
			recognized = true
			in_block = true
			if line in seen_diag {
				hide_block = true
				c.hide()
				continue
			}
			seen_diag[line] = true
			file := vlang_diag_file(line)
			hide_block = file != '' && file == last_file
			if file != '' {
				last_file = file
			}
			c.keep(line)
			continue
		}
		if in_block {
			if vlang_is_snippet_line(line) || line == '' {
				if hide_block {
					c.hide()
				} else {
					c.keep(line)
				}
				continue
			}
			in_block = false
			hide_block = false
		}
		if vlang_is_compiler_header(line) {
			c.hide()
			continue
		}
		c.keep(line)
	}
	if !recognized {
		return raw
	}
	return vlang_join(c.finish(), raw)
}

// VVetFilter compresses `v vet` output.
pub struct VVetFilter {}

// label returns the short filter name recorded in stats.
pub fn (f VVetFilter) label() string {
	return 'v-vet'
}

// matches reports whether argv runs `v vet`.
pub fn (f VVetFilter) matches(argv []string) bool {
	return command_name(argv) == 'v' && vlang_subcommand(argv) == 'vet'
}

// compress keeps every diagnostic once and collapses progress lines and
// repeated diagnostics.
pub fn (f VVetFilter) compress(raw string, argv []string) !string {
	if raw == '' {
		return raw
	}
	mut c := VlangCut{
		hint: command_text(argv)
	}
	mut seen := map[string]bool{}
	mut recognized := false
	for line in vlang_lines(raw) {
		if vlang_is_vet_diag(line) {
			recognized = true
			if line in seen {
				c.hide()
				continue
			}
			seen[line] = true
			c.keep(line)
			continue
		}
		if line.starts_with('Note: ') {
			recognized = true
			c.keep(line)
			continue
		}
		if line == '' || line.starts_with('vetting ') {
			c.hide()
			continue
		}
		c.keep(line)
	}
	if !recognized {
		return raw
	}
	return vlang_join(c.finish(), raw)
}

// VFmtFilter compresses `v fmt -verify` and `v fmt -w` output.
pub struct VFmtFilter {}

// label returns the short filter name recorded in stats.
pub fn (f VFmtFilter) label() string {
	return 'v-fmt'
}

// matches reports whether argv verifies or writes formatting.
pub fn (f VFmtFilter) matches(argv []string) bool {
	if command_name(argv) != 'v' || vlang_subcommand(argv) != 'fmt' {
		return false
	}
	return vlang_has_flag(argv, '-verify') || vlang_has_flag(argv, '-w')
}

// compress keeps the total and the first vlang_fmt_path_cap file paths, and
// collapses the rest plus repeated paths.
pub fn (f VFmtFilter) compress(raw string, argv []string) !string {
	if raw == '' {
		return raw
	}
	mut c := VlangCut{
		hint: command_text(argv)
	}
	mut seen := map[string]bool{}
	mut recognized := false
	mut kept_paths := 0
	for line in vlang_lines(raw) {
		if vlang_is_fmt_path_line(line) {
			recognized = true
			if line in seen || kept_paths >= vlang_fmt_path_cap {
				c.hide()
				continue
			}
			seen[line] = true
			kept_paths++
			c.keep(line)
			continue
		}
		if vlang_is_fmt_total(line) || line.starts_with('vfmt error:') {
			recognized = true
			c.keep(line)
			continue
		}
		if line == '' {
			c.hide()
			continue
		}
		c.keep(line)
	}
	if !recognized {
		return raw
	}
	return vlang_join(c.finish(), raw)
}

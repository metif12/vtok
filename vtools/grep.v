module vtools

import os

// grep searches each input line for PATTERN and prints the matching lines.
// PATTERN is a plain literal string, not a regular expression.
// Flags: -i ignore case, -n print line numbers, -v invert the match,
// -c print only a count per input, -r recurse into directories.
// With no path it reads stdin.
//
// usage: grep [-i] [-n] [-v] [-c] [-r] PATTERN [path...]
pub fn grep(args []string) ToolResult {
	mut icase := false
	mut line_numbers := false
	mut invert := false
	mut count_only := false
	mut recursive := false
	mut positional := []string{}
	mut options_done := false
	for arg in args {
		if options_done {
			positional << arg
			continue
		}
		if arg == '--' {
			options_done = true
			continue
		}
		if arg == '-' || !arg.starts_with('-') {
			positional << arg
			continue
		}
		for ch in arg[1..] {
			if ch == u8(`i`) {
				icase = true
			} else if ch == u8(`n`) {
				line_numbers = true
			} else if ch == u8(`v`) {
				invert = true
			} else if ch == u8(`c`) {
				count_only = true
			} else if ch == u8(`r`) {
				recursive = true
			} else {
				return ToolResult{
					output:    'grep: unsupported option ${arg} (install the real tool for full support)\n'
					exit_code: 2
				}
			}
		}
	}
	if positional.len == 0 {
		return ToolResult{
			output:    'grep: usage: grep [-i] [-n] [-v] [-c] [-r] PATTERN [path...] (PATTERN is literal, not a regex)\n'
			exit_code: 2
		}
	}
	pattern := positional[0]
	mut paths := positional[1..].clone()
	if paths.len == 0 {
		paths = ['-']
	}
	show_name := recursive || paths.len > 1
	mut out_lines := []string{}
	mut matched_any := false
	mut had_error := false
	for path in paths {
		if path != '-' && os.is_dir(path) {
			if !recursive {
				out_lines << 'grep: ${path}: Is a directory'
				had_error = true
				continue
			}
			for file in walk_files(path) {
				text := read_arg(file) or {
					out_lines << 'grep: ${file}: No such file or directory'
					had_error = true
					continue
				}
				selected := grep_one(text, file, true, pattern, icase, invert, line_numbers, count_only, mut out_lines)
				if selected > 0 {
					matched_any = true
				}
			}
			continue
		}
		text := read_arg(path) or {
			if os.is_dir(path) {
				out_lines << 'grep: ${path}: Is a directory'
			} else if os.exists(path) {
				out_lines << 'grep: ${path}: ${err.msg()}'
			} else {
				out_lines << 'grep: ${path}: No such file or directory'
			}
			had_error = true
			continue
		}
		src_show := show_name && path != '-'
		selected := grep_one(text, path, src_show, pattern, icase, invert, line_numbers, count_only, mut out_lines)
		if selected > 0 {
			matched_any = true
		}
	}
	mut out := ''
	if out_lines.len > 0 {
		out = out_lines.join('\n') + '\n'
	}
	if had_error {
		return ToolResult{
			output:    out
			exit_code: 2
		}
	}
	if matched_any {
		return ToolResult{
			output:    out
			exit_code: 0
		}
	}
	return ToolResult{
		output:    out
		exit_code: 1
	}
}

// grep_one searches one input text and appends what grep prints for it to
// out. It returns the number of selected lines.
fn grep_one(text string, name string, show_name bool, pattern string, icase bool, invert bool, line_numbers bool, count_only bool, mut out []string) int {
	needle := if icase { pattern.to_lower() } else { pattern }
	name_prefix := if show_name { '${name}:' } else { '' }
	lines := split_lines(text)
	mut selected := 0
	for idx, line in lines {
		hit := grep_hit(line, needle, icase)
		if hit != invert {
			selected++
			if !count_only {
				if line_numbers {
					num := idx + 1
					out << '${name_prefix}${num}:${line}'
				} else {
					out << '${name_prefix}${line}'
				}
			}
		}
	}
	if count_only {
		out << '${name_prefix}${selected}'
	}
	return selected
}

// grep_hit reports whether line contains needle, honoring -i.
fn grep_hit(line string, needle string, icase bool) bool {
	if needle == '' {
		return true
	}
	haystack := if icase { line.to_lower() } else { line }
	return haystack.contains(needle)
}

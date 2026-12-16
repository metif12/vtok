module vtools

import os

// tail is the builtin tail(1) entry point.
pub fn tail(args []string) ToolResult {
	mut count := 10
	mut files := []string{}
	mut i := 0
	for i < args.len {
		arg := args[i]
		if arg == '-' {
			files << arg
		} else if arg == '-n' {
			if i + 1 >= args.len {
				return ToolResult{
					output:    'tail: option requires an argument -- n\n'
					exit_code: 1
				}
			}
			i++
			value := args[i]
			if tail_all_digits(value) {
				count = value.int()
			} else if value.starts_with('-') {
				return tail_unsupported(value)
			} else {
				return ToolResult{
					output:    "tail: invalid number of lines: '${value}'\n"
					exit_code: 1
				}
			}
		} else if arg.starts_with('-') && arg.len > 1 {
			if tail_all_digits(arg[1..]) {
				count = arg[1..].int()
			} else {
				return tail_unsupported(arg)
			}
		} else {
			files << arg
		}
		i++
	}
	if files.len == 0 {
		files << '-'
	}
	mut out := ''
	mut failed := false
	multiple := files.len > 1
	for index, file in files {
		if multiple {
			if index > 0 {
				out += '\n'
			}
			out += '==> ${tail_display_name(file)} <==\n'
		}
		content := read_arg(file) or {
			if os.exists(file) {
				out += "tail: cannot open '${file}' for reading: ${err.msg()}\n"
			} else {
				out += "tail: cannot open '${file}' for reading: No such file or directory\n"
			}
			failed = true
			continue
		}
		out += tail_last_lines(content, count)
	}
	return ToolResult{
		output:    out
		exit_code: if failed { 1 } else { 0 }
	}
}

// tail_last_lines returns the last n lines of text as raw bytes.
fn tail_last_lines(text string, n int) string {
	if n <= 0 || text == '' {
		return ''
	}
	mut newlines := 0
	for i in 0 .. text.len {
		if text[i] == `\n` {
			newlines++
		}
	}
	mut line_count := newlines
	if text[text.len - 1] != `\n` {
		line_count++
	}
	if n >= line_count {
		return text
	}
	start_line := line_count - n
	mut seen := 0
	mut offset := 0
	for i in 0 .. text.len {
		if text[i] == `\n` {
			seen++
			if seen == start_line {
				offset = i + 1
				break
			}
		}
	}
	return text[offset..]
}

// tail_display_name is the GNU header name for one input argument.
fn tail_display_name(file string) string {
	if file == '-' {
		return 'standard input'
	}
	return file
}

// tail_all_digits reports whether s is a non-empty run of decimal digits.
fn tail_all_digits(s string) bool {
	if s == '' {
		return false
	}
	for i in 0 .. s.len {
		if s[i] < `0` || s[i] > `9` {
			return false
		}
	}
	return true
}

// tail_unsupported reports a flag the builtin deliberately does not implement.
fn tail_unsupported(flag string) ToolResult {
	return ToolResult{
		output:    'tail: unsupported option ${flag} (install the real tool for full support)\n'
		exit_code: 2
	}
}

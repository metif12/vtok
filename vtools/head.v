module vtools

import os

// head is the builtin head(1) entry point.
pub fn head(args []string) ToolResult {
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
					output:    'head: option requires an argument -- n\n'
					exit_code: 1
				}
			}
			i++
			value := args[i]
			if head_all_digits(value) {
				count = value.int()
			} else if value.starts_with('-') {
				return head_unsupported(value)
			} else {
				return ToolResult{
					output:    "head: invalid number of lines: '${value}'\n"
					exit_code: 1
				}
			}
		} else if arg.starts_with('-') && arg.len > 1 {
			if head_all_digits(arg[1..]) {
				count = arg[1..].int()
			} else {
				return head_unsupported(arg)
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
			out += '==> ${head_display_name(file)} <==\n'
		}
		content := read_arg(file) or {
			if os.exists(file) {
				out += "head: cannot open '${file}' for reading: ${err.msg()}\n"
			} else {
				out += "head: cannot open '${file}' for reading: No such file or directory\n"
			}
			failed = true
			continue
		}
		out += head_first_lines(content, count)
	}
	return ToolResult{
		output:    out
		exit_code: if failed { 1 } else { 0 }
	}
}

// head_first_lines returns the first n lines of text as raw bytes.
fn head_first_lines(text string, n int) string {
	if n <= 0 {
		return ''
	}
	mut seen := 0
	for i in 0 .. text.len {
		if text[i] == `\n` {
			seen++
			if seen == n {
				return text[..i + 1]
			}
		}
	}
	return text
}

// head_display_name is the GNU header name for one input argument.
fn head_display_name(file string) string {
	if file == '-' {
		return 'standard input'
	}
	return file
}

// head_all_digits reports whether s is a non-empty run of decimal digits.
fn head_all_digits(s string) bool {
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

// head_unsupported reports a flag the builtin deliberately does not implement.
fn head_unsupported(flag string) ToolResult {
	return ToolResult{
		output:    'head: unsupported option ${flag} (install the real tool for full support)\n'
		exit_code: 2
	}
}

module vtools

import os

// cat is the builtin cat(1) entry point.
pub fn cat(args []string) ToolResult {
	mut number := false
	mut files := []string{}
	mut options_done := false
	for arg in args {
		if options_done {
			files << arg
		} else if arg == '--' {
			options_done = true
		} else if arg == '-' {
			files << arg
		} else if arg == '-n' {
			number = true
		} else if arg.starts_with('-') && arg.len > 1 {
			return cat_unsupported(arg)
		} else {
			files << arg
		}
	}
	if files.len == 0 {
		files << '-'
	}
	mut out := ''
	mut exit_code := 0
	mut line_no := 1
	mut at_line_start := true
	for file in files {
		content := read_arg(file) or {
			if os.is_dir(file) {
				out += 'cat: ${file}: Is a directory\n'
			} else if os.exists(file) {
				out += 'cat: ${file}: ${err.msg()}\n'
			} else {
				out += 'cat: ${file}: No such file or directory\n'
			}
			exit_code = 1
			continue
		}
		if !number {
			out += content
			continue
		}
		for i in 0 .. content.len {
			if at_line_start {
				out += cat_line_number(line_no)
				line_no++
				at_line_start = false
			}
			out += content[i..i + 1]
			if content[i] == `\n` {
				at_line_start = true
			}
		}
	}
	return ToolResult{
		output:    out
		exit_code: exit_code
	}
}

// cat_line_number formats one line number the way GNU cat -n does: right
// aligned in six columns followed by a tab.
fn cat_line_number(n int) string {
	digits := '${n}'
	mut padding := 6 - digits.len
	mut out := ''
	for padding > 0 {
		out += ' '
		padding--
	}
	return out + digits + '\t'
}

// cat_unsupported reports a flag the builtin deliberately does not implement.
fn cat_unsupported(flag string) ToolResult {
	return ToolResult{
		output:    'cat: unsupported option ${flag} (install the real tool for full support)\n'
		exit_code: 2
	}
}

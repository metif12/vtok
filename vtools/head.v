module vtools

import os

// head is the builtin head(1) entry point.
pub fn head(args []string) ToolResult {
	mut count := 10
	mut files := []string{}
	mut options_done := false
	mut i := 0
	for i < args.len {
		arg := args[i]
		if options_done {
			files << arg
		} else if arg == '--' {
			options_done = true
		} else if arg == '-' {
			files << arg
		} else if arg == '-n' || (arg.starts_with('-n') && arg.len > 2) {
			mut value := ''
			if arg == '-n' {
				if i + 1 >= args.len {
					return ToolResult{
						output:    'head: option requires an argument -- n\n'
						exit_code: 1
					}
				}
				i++
				value = args[i]
			} else {
				value = arg[2..]
			}
			if value.starts_with('-') {
				return head_unsupported(value)
			}
			count = parse_count(value) or {
				return ToolResult{
					output:    "head: invalid number of lines: '${value}'\n"
					exit_code: 1
				}
			}
		} else if arg.starts_with('-') && arg.len > 1 {
			if c := parse_count(arg[1..]) {
				count = c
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
		if os.is_dir(file) {
			out += "head: cannot open '${file}' for reading: Is a directory\n"
			failed = true
			continue
		}
		mut reader := new_line_reader(file) or {
			if os.exists(file) {
				out += "head: cannot open '${file}' for reading: ${err.msg()}\n"
			} else {
				out += "head: cannot open '${file}' for reading: No such file or directory\n"
			}
			failed = true
			continue
		}
		mut n := 0
		for n < count {
			line := reader.next() or { break }
			out += line
			n++
		}
		reader.close()
	}
	return ToolResult{
		output:    out
		exit_code: if failed { 1 } else { 0 }
	}
}

// head_display_name is the GNU header name for one input argument.
fn head_display_name(file string) string {
	if file == '-' {
		return 'standard input'
	}
	return file
}

// head_unsupported reports a flag the builtin deliberately does not implement.
fn head_unsupported(flag string) ToolResult {
	return ToolResult{
		output:    'head: unsupported option ${flag} (install the real tool for full support)\n'
		exit_code: 2
	}
}

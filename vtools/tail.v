module vtools

import os

// tail is the builtin tail(1) entry point.
pub fn tail(args []string) ToolResult {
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
						output:    'tail: option requires an argument -- n\n'
						exit_code: 1
					}
				}
				i++
				value = args[i]
			} else {
				value = arg[2..]
			}
			if value.starts_with('-') {
				return tail_unsupported(value)
			}
			count = parse_count(value) or {
				return ToolResult{
					output:    "tail: invalid number of lines: '${value}'\n"
					exit_code: 1
				}
			}
		} else if arg.starts_with('-') && arg.len > 1 {
			if c := parse_count(arg[1..]) {
				count = c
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
		if os.is_dir(file) {
			out += "tail: cannot open '${file}' for reading: Is a directory\n"
			failed = true
			continue
		}
		mut reader := new_line_reader(file) or {
			if os.exists(file) {
				out += "tail: cannot open '${file}' for reading: ${err.msg()}\n"
			} else {
				out += "tail: cannot open '${file}' for reading: No such file or directory\n"
			}
			failed = true
			continue
		}
		// Keep only the last `count` lines: the buffer is trimmed in bulk so
		// the cost stays linear in the input.
		mut ring := []string{}
		for {
			line := reader.next() or { break }
			ring << line
			if count <= 0 {
				ring.clear()
			} else if ring.len >= count * 2 {
				ring = ring[ring.len - count..].clone()
			}
		}
		reader.close()
		start := if ring.len > count { ring.len - count } else { 0 }
		out += ring[start..].join('')
	}
	return ToolResult{
		output:    out
		exit_code: if failed { 1 } else { 0 }
	}
}

// tail_display_name is the GNU header name for one input argument.
fn tail_display_name(file string) string {
	if file == '-' {
		return 'standard input'
	}
	return file
}

// tail_unsupported reports a flag the builtin deliberately does not implement.
fn tail_unsupported(flag string) ToolResult {
	return ToolResult{
		output:    'tail: unsupported option ${flag} (install the real tool for full support)\n'
		exit_code: 2
	}
}

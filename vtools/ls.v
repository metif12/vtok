module vtools

import os

// ls is the builtin ls(1) entry point.
// It supports [-a] [-1] [-l] [path...], with "." as the default path.
// Entries are printed one name per line, sorted lexicographically; GNU's
// multi-column layout is not reproduced, so -1 selects the only (default)
// non-long format and is otherwise a no-op.
// -a also shows dot entries (but not "." or "..", which os.ls never returns).
// -l prints a simplified long format: a ten character type/permission column
// from os.stat, the size right-aligned, then the name.
// Directory operands get a "<dir>:" header when more than one operand is
// given, and operands are processed in the order given.
pub fn ls(args []string) ToolResult {
	mut show_all := false
	mut long := false
	mut operands := []string{}
	mut options_done := false
	for arg in args {
		if options_done || arg == '-' || !arg.starts_with('-') {
			operands << arg
			continue
		}
		if arg == '--' {
			options_done = true
			continue
		}
		for flag in arg[1..] {
			match flag {
				`a` {
					show_all = true
				}
				`1` {}
				`l` {
					long = true
				}
				else {
					return ToolResult{
						output:    "ls: unsupported flag '${arg}' (this builtin supports [-a] [-1] [-l] [path...])\n"
						exit_code: 2
					}
				}
			}
		}
	}
	if operands.len == 0 {
		operands << '.'
	}
	mut lines := []string{}
	mut exit_code := 0
	multiple := operands.len > 1
	for operand in operands {
		if !os.exists(operand) {
			lines << "ls: cannot access '${operand}': No such file or directory"
			exit_code = 2
			continue
		}
		if os.is_dir(operand) {
			if multiple {
				lines << '${operand}:'
			}
			entries := os.ls(operand) or {
				lines << "ls: cannot open directory '${operand}': ${err.msg()}"
				exit_code = 2
				continue
			}
			mut names := []string{}
			for entry in entries {
				if !show_all && entry.starts_with('.') {
					continue
				}
				names << entry
			}
			names.sort()
			for name in names {
				if long {
					lines << ls_long(os.join_path(operand, name), name)
				} else {
					lines << name
				}
			}
		} else if long {
			lines << ls_long(operand, operand)
		} else {
			lines << operand
		}
	}
	mut output := lines.join('\n')
	if output.len > 0 {
		output += '\n'
	}
	return ToolResult{
		output:    output
		exit_code: exit_code
	}
}

// ls_long renders one simplified long-format line for path, displayed as name.
fn ls_long(path string, name string) string {
	st := os.stat(path) or {
		return '?????????? ${u64(0):10} ${name}'
	}
	mut mode := []u8{len: 10, init: `-`}
	if os.is_link(path) {
		mode[0] = `l`
	} else if os.is_dir(path) {
		mode[0] = `d`
	}
	bits := [0o400, 0o200, 0o100, 0o040, 0o020, 0o010, 0o004, 0o002, 0o001]
	letters := 'rwxrwxrwx'
	for i, bit in bits {
		if st.mode & u32(bit) != 0 {
			mode[i + 1] = letters[i]
		}
	}
	return '${mode.bytestr()} ${st.size:10} ${name}'
}

module vtools

import os

// tree_max_entries caps one tree listing so a huge directory cannot flood an
// agent.
const tree_max_entries = 500

// tree is the builtin tree(1) entry point.
// It supports [-a] [-L depth] [path], with "." as the default path.
// Entries are sorted per directory and drawn with box connectors; links are
// shown but never followed, so a link cycle cannot loop forever.
pub fn tree(args []string) ToolResult {
	mut show_all := false
	mut depth := 0
	mut path := ''
	mut options_done := false
	mut i := 0
	for i < args.len {
		arg := args[i]
		if options_done || arg == '-' || !arg.starts_with('-') {
			if path != '' {
				return tree_bad_args()
			}
			path = arg
			i++
			continue
		}
		if arg == '--' {
			options_done = true
			i++
			continue
		}
		if arg == '-L' {
			if i + 1 >= args.len {
				return tree_bad_args()
			}
			i++
			depth = parse_count(args[i]) or { return tree_bad_args() }
			i++
			continue
		}
		if arg.starts_with('-L') && arg.len > 2 {
			depth = parse_count(arg[2..]) or { return tree_bad_args() }
			i++
			continue
		}
		for flag in arg[1..] {
			match flag {
				`a` {
					show_all = true
				}
				else {
					return ToolResult{
						output:    "tree: unsupported flag '${arg}' (this builtin supports [-a] [-L depth] [path])\n"
						exit_code: 2
					}
				}
			}
		}
		i++
	}
	if path == '' {
		path = '.'
	}
	if !os.exists(path) {
		return ToolResult{
			output:    'tree: ${path}: No such file or directory\n'
			exit_code: 1
		}
	}
	mut out := []string{}
	out << path
	mut st := TreeState{}
	if os.is_dir(path) && !os.is_link(path) {
		tree_walk(path, '', 1, depth, show_all, mut st)
	} else {
		st.files = 1
	}
	out << st.out
	if st.truncated {
		out << '... [more entries hidden]'
	}
	out << ''
	out << '${st.dirs} ${if st.dirs == 1 { 'directory' } else { 'directories' }}, ${st.files} ${if st.files == 1 {
		'file'
	} else {
		'files'
	}}'
	return ToolResult{
		output:    out.join('\n') + '\n'
		exit_code: 0
	}
}

// TreeState carries the listing and its counters through the recursion.
struct TreeState {
mut:
	out       []string
	dirs      int
	files     int
	truncated bool
}

// tree_walk lists path's children under prefix, counting dirs and files.
fn tree_walk(path string, prefix string, level int, max_depth int, show_all bool, mut st TreeState) {
	if st.truncated {
		return
	}
	entries := os.ls(path) or { return }
	mut names := []string{}
	for entry in entries {
		if !show_all && entry.starts_with('.') {
			continue
		}
		names << entry
	}
	names.sort()
	for idx, name in names {
		if st.out.len >= tree_max_entries {
			st.truncated = true
			return
		}
		full := os.join_path(path, name)
		last := idx == names.len - 1
		branch := if last { '└── ' } else { '├── ' }
		st.out << prefix + branch + name
		is_dir := os.is_dir(full) && !os.is_link(full)
		if is_dir {
			st.dirs++
			if max_depth == 0 || level < max_depth {
				next_prefix := prefix + if last { '    ' } else { '│   ' }
				tree_walk(full, next_prefix, level + 1, max_depth, show_all, mut st)
			}
		} else {
			st.files++
		}
	}
}

// tree_bad_args reports a malformed command line.
fn tree_bad_args() ToolResult {
	return ToolResult{
		output:    'tree: usage: tree [-a] [-L depth] [path]\n'
		exit_code: 2
	}
}

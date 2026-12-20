module vtools

import os

// find is the builtin find(1) entry point.
// It supports [path] [-name PATTERN] [-type f|d], with "." as the default
// path. The walk prints every matching entry, the start path included, one
// per line. -name understands only * and ? wildcards and matches the
// basename case-sensitively; -type f selects files and d directories.
// Entries are emitted in sorted order per directory (GNU find uses the raw
// directory order) and links are never followed.
pub fn find(args []string) ToolResult {
	mut path := '.'
	mut path_set := false
	mut pattern := ''
	mut has_name := false
	mut typ := ''
	mut has_type := false
	mut options_done := false
	mut i := 0
	for i < args.len {
		arg := args[i]
		if !options_done && arg == '--' {
			options_done = true
			i++
			continue
		}
		if !options_done && (arg == '-name' || arg == '-type') {
			if i + 1 >= args.len {
				return ToolResult{
					output:    "find: missing argument to '${arg}'\n"
					exit_code: 2
				}
			}
			value := args[i + 1]
			if arg == '-name' {
				pattern = value
				has_name = true
			} else {
				if value != 'f' && value != 'd' {
					return ToolResult{
						output:    "find: unknown argument to -type: '${value}'\n"
						exit_code: 2
					}
				}
				typ = value
				has_type = true
			}
			i += 2
			continue
		}
		if (!options_done && arg.starts_with('-')) || path_set {
			return ToolResult{
				output:    'find: unsupported argument ${arg} (this builtin supports [path] [-name PATTERN] [-type f|d])\n'
				exit_code: 2
			}
		}
		path = arg
		path_set = true
		i++
	}
	if !os.exists(path) {
		return ToolResult{
			output:    "find: '${path}': No such file or directory\n"
			exit_code: 1
		}
	}
	mut matches := []string{}
	find_walk(path, pattern, has_name, typ, has_type, mut matches)
	mut output := matches.join('\n')
	if output.len > 0 {
		output += '\n'
	}
	return ToolResult{
		output:    output
		exit_code: 0
	}
}

// find_walk visits path and its descendants, appending the entries that match
// the predicates. Links are reported but never descended into.
fn find_walk(path string, pattern string, has_name bool, typ string, has_type bool, mut matches []string) {
	if find_match(path, pattern, has_name, typ, has_type) {
		matches << path
	}
	if os.is_link(path) || !os.is_dir(path) {
		return
	}
	entries := os.ls(path) or { return }
	mut names := entries.clone()
	names.sort()
	for name in names {
		find_walk(os.join_path(path, name), pattern, has_name, typ, has_type, mut matches)
	}
}

// find_match reports whether path satisfies the -name and -type predicates.
fn find_match(path string, pattern string, has_name bool, typ string, has_type bool) bool {
	if has_name && !find_glob(pattern, os.base(path)) {
		return false
	}
	if has_type {
		if os.is_link(path) {
			return false
		}
		if typ == 'd' && !os.is_dir(path) {
			return false
		}
		if typ == 'f' && !os.is_file(path) {
			return false
		}
	}
	return true
}

// find_glob matches text against a pattern where * matches any run of bytes
// and ? matches exactly one byte. Everything else is a literal, case-sensitive
// comparison. It runs iteratively with one backtrack point, so a long text and
// a pattern full of stars cannot overflow the stack.
fn find_glob(pattern string, text string) bool {
	mut p := 0
	mut t := 0
	mut star := -1
	mut resume := 0
	for t < text.len {
		if p < pattern.len && (pattern[p] == `?` || pattern[p] == text[t]) {
			p++
			t++
		} else if p < pattern.len && pattern[p] == `*` {
			star = p
			resume = t
			p++
		} else if star >= 0 {
			resume++
			t = resume
			p = star + 1
		} else {
			return false
		}
	}
	for p < pattern.len && pattern[p] == `*` {
		p++
	}
	return p == pattern.len
}

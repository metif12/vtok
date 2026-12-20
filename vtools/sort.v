module vtools

import os

// sort_tool sorts lines like sort(1), with the small flag set -r, -n and -u.
// Files are read in order ('-' or no file is stdin) and all their lines are
// sorted together: lexicographically by byte order by default, numerically
// with -n (the leading number is used, lines without one count as 0).
// -r reverses the order. -u keeps the first line of each run of equal keys
// (equal numeric value with -n, equal text otherwise), like GNU sort.
pub fn sort_tool(args []string) ToolResult {
	mut reverse := false
	mut numeric := false
	mut unique := false
	mut files := []string{}
	mut no_more_flags := false
	mut i := 0
	for i < args.len {
		arg := args[i]
		i++
		if no_more_flags || arg == '-' || !arg.starts_with('-') {
			files << arg
			continue
		}
		if arg == '--' {
			no_more_flags = true
			continue
		}
		for ch in arg[1..] {
			if ch == u8(`r`) {
				reverse = true
			} else if ch == u8(`n`) {
				numeric = true
			} else if ch == u8(`u`) {
				unique = true
			} else {
				return ToolResult{
					output:    'sort: unsupported option ${arg} (install the real tool for full support)\n'
					exit_code: 2
				}
			}
		}
	}
	if files.len == 0 {
		files = ['-']
	}
	mut lines := []string{}
	for path in files {
		part := read_arg(path) or {
			if os.is_dir(path) {
				return ToolResult{
					output:    'sort: ${path}: Is a directory\n'
					exit_code: 2
				}
			}
			return ToolResult{
				output:    'sort: ${path}: No such file or directory\n'
				exit_code: 2
			}
		}
		// Each input keeps its own line boundaries: a file without a trailing
		// newline must not merge its last line with the next file's first.
		lines << split_lines(part)
	}
	sort_lines(mut lines, numeric, reverse)
	if unique {
		mut kept := []string{}
		for line in lines {
			if kept.len == 0 || !sort_same_key(kept[kept.len - 1], line, numeric) {
				kept << line
			}
		}
		lines = kept.clone()
	}
	mut out := ''
	for line in lines {
		out += line + '\n'
	}
	return ToolResult{
		output:    out
		exit_code: 0
	}
}

// sort_same_key reports whether a and b are duplicates for -u: the same
// numeric value with -n, or the same text otherwise.
fn sort_same_key(a string, b string, numeric bool) bool {
	if numeric {
		return sort_number(a) == sort_number(b)
	}
	return a == b
}

// sort_lines sorts lines in place with a stable merge sort.
fn sort_lines(mut lines []string, numeric bool, reverse bool) {
	if lines.len < 2 {
		return
	}
	mut buf := []string{len: lines.len}
	sort_merge(mut lines, mut buf, 0, lines.len, numeric, reverse)
}

// sort_merge sorts lines[lo..hi], using buf as scratch space.
fn sort_merge(mut lines []string, mut buf []string, lo int, hi int, numeric bool, reverse bool) {
	if hi - lo < 2 {
		return
	}
	mid := lo + (hi - lo) / 2
	sort_merge(mut lines, mut buf, lo, mid, numeric, reverse)
	sort_merge(mut lines, mut buf, mid, hi, numeric, reverse)
	mut left := lo
	mut right := mid
	mut k := lo
	for left < mid && right < hi {
		if sort_before(lines[right], lines[left], numeric, reverse) {
			buf[k] = lines[right]
			right++
		} else {
			buf[k] = lines[left]
			left++
		}
		k++
	}
	for left < mid {
		buf[k] = lines[left]
		left++
		k++
	}
	for right < hi {
		buf[k] = lines[right]
		right++
		k++
	}
	for x := lo; x < hi; x++ {
		lines[x] = buf[x]
	}
}

// sort_before reports whether a must come before b under the active flags.
fn sort_before(a string, b string, numeric bool, reverse bool) bool {
	mut cmp := 0
	if numeric {
		na := sort_number(a)
		nb := sort_number(b)
		if na < nb {
			cmp = -1
		} else if na > nb {
			cmp = 1
		} else {
			cmp = a.compare(b)
		}
	} else {
		cmp = a.compare(b)
	}
	if reverse {
		return cmp > 0
	}
	return cmp < 0
}

// sort_number parses the leading number of a line for -n. A line without a
// number counts as 0, like GNU sort's numeric comparison.
fn sort_number(line string) f64 {
	mut i := 0
	for i < line.len && (line[i] == u8(` `) || line[i] == u8(`\t`)) {
		i++
	}
	mut sign := 1.0
	if i < line.len && (line[i] == u8(`-`) || line[i] == u8(`+`)) {
		if line[i] == u8(`-`) {
			sign = -1.0
		}
		i++
	}
	mut value := 0.0
	mut digits := 0
	for i < line.len && line[i] >= u8(`0`) && line[i] <= u8(`9`) {
		value = value * 10.0 + f64(line[i] - u8(`0`))
		i++
		digits++
	}
	if i < line.len && line[i] == u8(`.`) {
		i++
		mut scale := 0.1
		for i < line.len && line[i] >= u8(`0`) && line[i] <= u8(`9`) {
			value += f64(line[i] - u8(`0`)) * scale
			scale *= 0.1
			i++
			digits++
		}
	}
	if digits == 0 {
		return 0.0
	}
	return sign * value
}

module filter

import config

const fs_search_cap_per_file = 4
const fs_search_line_max = 160
const fs_cat_head_max = 100
const fs_cat_tail_max = 20
const fs_head_max = 100
const fs_tail_max = 100

// fs_filters returns the filters for filesystem and search commands.
fn fs_filters() []Filter {
	mut fs := []Filter{}
	fs << LsFilter{}
	fs << SearchFilter{ name: 'grep' }
	fs << SearchFilter{ name: 'rg' }
	fs << CatFilter{}
	fs << HeadFilter{}
	fs << TailFilter{}
	return fs
}

// LsFilter compresses `ls` output into a tree with file counts.
pub struct LsFilter {}

// label returns the short filter name recorded in stats.
pub fn (f LsFilter) label() string {
	return 'ls'
}

// matches reports whether argv is `ls` or its GNU variant `dir`.
pub fn (f LsFilter) matches(argv []string) bool {
	if argv.len == 0 {
		return false
	}
	name := command_name(argv)
	return name == 'ls' || name == 'dir'
}

// compress renders entries as a tree; long listing columns are dropped.
pub fn (f LsFilter) compress(raw string, argv []string) !string {
	cfg := config.load()
	return fs_compress_ls(raw, command_text(argv), cfg.max_ls_names)
}

struct FsLsEntry {
	path   string
	is_dir bool
}

fn fs_compress_ls(raw string, cmd string, max_names int) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut entries := []FsLsEntry{}
	mut section := ''
	mut root := ''
	mut recursive := false
	mut typed := false
	mut sections := map[string]bool{}
	for line in lines {
		trimmed := line.trim_right(' \r')
		if trimmed.trim_space() == '' {
			continue
		}
		if trimmed.starts_with('total ') && trimmed.fields().len == 2 {
			continue
		}
		if trimmed.ends_with(':') && !trimmed.contains(' ') {
			recursive = true
			typed = true
			section = trimmed[..trimmed.len - 1]
			sections[section.trim_right('/')] = true
			if root == '' {
				root = section
			}
			continue
		}
		if fs_is_ls_long_line(trimmed) {
			typed = true
			if e := fs_parse_ls_long(trimmed) {
				entries << fs_ls_entry_at(section, e, recursive)
			}
			continue
		}
		name := trimmed.trim_space()
		if name == '.' || name == '..' {
			continue
		}
		is_dir := name.ends_with('/')
		if is_dir {
			typed = true
		}
		entries << fs_ls_entry_at(section, FsLsEntry{
			path:   name.trim_right('/')
			is_dir: is_dir
		}, recursive)
	}
	if entries.len == 0 {
		return raw
	}
	if !typed {
		// A plain `ls` line carries no type, so any dir/file split would be a
		// guess. Keep the names, capped like the typed listing, and drop only
		// the type labels. A listing that fits the cap is not worth rewriting.
		if entries.len <= max_names {
			return raw
		}
		noun := fs_count_label(entries.len, 'entry', 'entries')
		hidden := entries.len - max_names
		mut names := []string{}
		for i in 0 .. max_names {
			names << entries[i].path
		}
		names_line := '  ' + names.join(' ') + ' ... ${hidden} more'
		result := 'ls: ${noun}\n${names_line}\n[vtok] ${fs_count_label(hidden, 'entry', 'entries')} hidden; vtok bypass ${cmd} for full output'
		if result.len >= raw.len {
			return raw
		}
		return result
	}
	mut kids := map[string][]string{}
	mut dirs := map[string]bool{}
	mut seen := map[string]bool{}
	for e in entries {
		parts := e.path.split('/')
		mut parent := ''
		for i, part in parts {
			if part == '' {
				continue
			}
			path := if parent == '' { part } else { parent + '/' + part }
			last := i == parts.len - 1
			is_dir := if last { e.is_dir } else { true }
			if path !in seen {
				seen[path] = true
				mut siblings := kids[parent]
				siblings << path
				kids[parent] = siblings
			}
			if is_dir {
				dirs[path] = true
			}
			parent = path
		}
	}
	for s, _ in sections {
		if s != '' {
			dirs[s] = true
		}
	}
	mut file_total := 0
	mut dir_total := 0
	for path, _ in seen {
		if dirs[path] {
			dir_total++
		} else {
			file_total++
		}
	}
	root_path := if recursive { root } else { '' }
	root_label := if root_path == '' { '.' } else { root_path + '/' }
	mut out := []string{}
	total := dir_total + file_total
	out << 'ls: ${fs_count_label(total, 'entry', 'entries')} (${fs_count_label(dir_total, 'dir', 'dirs')}, ${fs_count_label(file_total, 'file', 'files')})'
	out << '${root_label} (${fs_count_label(fs_count_files(root_path, kids, dirs), 'file', 'files')})'
	truncated := fs_render_ls_dir(root_path, 1, max_names, kids, dirs, sections, mut out)
	if truncated > 0 {
		out << '[vtok] ${fs_count_label(truncated, 'entry', 'entries')} hidden; vtok bypass ${cmd} for full output'
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

fn fs_ls_entry_at(section string, e FsLsEntry, recursive bool) FsLsEntry {
	if !recursive || section == '' {
		return e
	}
	return FsLsEntry{
		path:   section + '/' + e.path
		is_dir: e.is_dir
	}
}

fn fs_is_ls_long_line(line string) bool {
	if line.len < 10 {
		return false
	}
	c := line[0]
	perm := line[1]
	kind := c == `-` || c == `d` || c == `l` || c == `b` || c == `c` || c == `p` || c == `s`
	if !(kind && (perm == `r` || perm == `w` || perm == `x` || perm == `-`)) {
		return false
	}
	// A plain name such as `drawing.png` opens like a long line; the column
	// count is what tells them apart.
	return line.fields().len >= 9
}

fn fs_parse_ls_long(line string) ?FsLsEntry {
	fields := line.fields()
	if fields.len < 9 {
		return none
	}
	mut name := fields[8..].join(' ')
	if idx := name.index(' -> ') {
		name = name[..idx]
	}
	name = name.trim_space()
	if name == '' || name == '.' || name == '..' {
		return none
	}
	return FsLsEntry{
		path:   name
		is_dir: line[0] == `d`
	}
}

fn fs_count_files(path string, kids map[string][]string, dirs map[string]bool) int {
	mut n := 0
	for child in kids[path] {
		if dirs[child] {
			n += fs_count_files(child, kids, dirs)
		} else {
			n++
		}
	}
	return n
}

fn fs_render_ls_dir(path string, depth int, max_names int, kids map[string][]string, dirs map[string]bool, sections map[string]bool, mut out []string) int {
	mut truncated := 0
	indent := '  '.repeat(depth)
	mut ds := []string{}
	mut fl := []string{}
	for child in kids[path] {
		if dirs[child] {
			ds << child
		} else {
			fl << child
		}
	}
	ds.sort()
	fl.sort()
	for d in ds {
		name := d.all_after_last('/')
		if d in sections {
			out << '${indent}${name}/ (${fs_count_label(fs_count_files(d, kids, dirs), 'file', 'files')})'
		} else {
			// Its contents were never listed, so a count would claim it is empty.
			out << '${indent}${name}/'
		}
		truncated += fs_render_ls_dir(d, depth + 1, max_names, kids, dirs, sections, mut out)
	}
	if fl.len == 0 {
		return truncated
	}
	limit := if fl.len > max_names { max_names } else { fl.len }
	mut names := []string{}
	for i in 0 .. limit {
		names << fl[i].all_after_last('/')
	}
	if fl.len > limit {
		truncated += fl.len - limit
		out << '${indent}${names.join(' ')} ... ${fl.len - limit} more'
	} else {
		out << '${indent}${names.join(' ')}'
	}
	return truncated
}

fn fs_count_label(n int, one string, many string) string {
	if n == 1 {
		return '1 ${one}'
	}
	return '${n} ${many}'
}

struct FsMatch {
	file    string
	line_no string
	content string
}

// SearchFilter compresses grep and rg match output into per-file groups.
pub struct SearchFilter {
	name string
}

// label returns the short filter name recorded in stats.
pub fn (f SearchFilter) label() string {
	return f.name
}

// matches reports whether argv is grep or rg, per the filter's name.
pub fn (f SearchFilter) matches(argv []string) bool {
	return argv.len >= 1 && command_name(argv) == f.name
}

// compress groups matches by file, cuts long lines and caps each file.
pub fn (f SearchFilter) compress(raw string, argv []string) !string {
	return fs_compress_search(raw, f.name, command_text(argv))
}

fn fs_compress_search(raw string, name string, cmd string) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut order := []string{}
	mut groups := map[string][]string{}
	mut extras := []string{}
	mut hidden := 0
	mut cut := 0
	mut matches := 0
	for line in lines {
		if line.trim_space() == '' {
			continue
		}
		if m := fs_parse_match(line) {
			matches++
			key := if m.file == '' { '(input)' } else { m.file }
			if key !in groups {
				order << key
			}
			content, was_cut := fs_cut_line(m.content, fs_search_line_max)
			if was_cut {
				cut++
			}
			groups[key] << '${m.line_no}: ${content}'
			continue
		}
		if line.starts_with('Binary file ') {
			extras << line
			continue
		}
		hidden++
	}
	if matches == 0 {
		return raw
	}
	mut out := []string{}
	match_noun := if matches == 1 { 'match' } else { 'matches' }
	file_noun := if order.len == 1 { 'file' } else { 'files' }
	out << '${name}: ${matches} ${match_noun} in ${order.len} ${file_noun}'
	mut truncated := 0
	for key in order {
		items := groups[key]
		if key != '(input)' {
			out << '${key} (${items.len})'
		}
		mut shown := 0
		for item in items {
			if shown >= fs_search_cap_per_file {
				truncated++
				continue
			}
			out << '  ${item}'
			shown++
		}
	}
	out << extras
	mut notes := []string{}
	if hidden + truncated > 0 {
		notes << '${hidden + truncated} lines hidden'
	}
	if cut > 0 {
		notes << '${cut} long ${if cut == 1 { 'line' } else { 'lines' }} cut'
	}
	if notes.len > 0 {
		out << '[vtok] ${notes.join(', ')}; vtok bypass ${cmd} for full output'
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

fn fs_parse_match(line string) ?FsMatch {
	mut i := 0
	for i < line.len && line[i].is_digit() {
		i++
	}
	if i > 0 && i < line.len && line[i] == `:` {
		return FsMatch{
			line_no: line[..i]
			content: line[i + 1..]
		}
	}
	for j in 0 .. line.len {
		if line[j] != `:` {
			continue
		}
		mut k := j + 1
		for k < line.len && line[k].is_digit() {
			k++
		}
		if k > j + 1 && k < line.len && line[k] == `:` {
			return FsMatch{
				file:    line[..j]
				line_no: line[j + 1..k]
				content: line[k + 1..]
			}
		}
	}
	return none
}

fn fs_cut_line(s string, limit int) (string, bool) {
	if s.len <= limit {
		return s, false
	}
	mut n := limit
	for n > 0 && s[n] >= 0x80 && s[n] < 0xc0 {
		n--
	}
	return s[..n] + '...', true
}

// CatFilter caps `cat` output to a head and tail window.
pub struct CatFilter {}

// label returns the short filter name recorded in stats.
pub fn (f CatFilter) label() string {
	return 'cat'
}

// matches reports whether argv is `cat`.
pub fn (f CatFilter) matches(argv []string) bool {
	return argv.len >= 1 && command_name(argv) == 'cat'
}

// compress keeps the first and last lines of a long file.
pub fn (f CatFilter) compress(raw string, argv []string) !string {
	return fs_cap_window(raw, command_text(argv), fs_cat_head_max, fs_cat_tail_max)
}

// HeadFilter caps `head` output.
pub struct HeadFilter {}

// label returns the short filter name recorded in stats.
pub fn (f HeadFilter) label() string {
	return 'head'
}

// matches reports whether argv is `head`.
pub fn (f HeadFilter) matches(argv []string) bool {
	return argv.len >= 1 && command_name(argv) == 'head'
}

// compress keeps the first lines of a long head.
pub fn (f HeadFilter) compress(raw string, argv []string) !string {
	return fs_cap_window(raw, command_text(argv), fs_head_max, 0)
}

// TailFilter caps `tail` output.
pub struct TailFilter {}

// label returns the short filter name recorded in stats.
pub fn (f TailFilter) label() string {
	return 'tail'
}

// matches reports whether argv is `tail`.
pub fn (f TailFilter) matches(argv []string) bool {
	return argv.len >= 1 && command_name(argv) == 'tail'
}

// compress keeps the last lines of a long tail.
pub fn (f TailFilter) compress(raw string, argv []string) !string {
	return fs_cap_window(raw, command_text(argv), 0, fs_tail_max)
}

fn fs_cap_window(raw string, cmd string, head_max int, tail_max int) string {
	lines := raw.split_into_lines()
	if lines.len <= head_max + tail_max {
		return raw
	}
	hidden := lines.len - head_max - tail_max
	note := fs_hidden_note(cmd, hidden)
	mut out := []string{}
	for i in 0 .. head_max {
		out << lines[i]
	}
	out << note
	for i in lines.len - tail_max .. lines.len {
		out << lines[i]
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

fn fs_hidden_note(cmd string, hidden int) string {
	noun := if hidden == 1 { 'line' } else { 'lines' }
	return '[vtok] ${hidden} ${noun} hidden; vtok bypass ${cmd} for full output'
}

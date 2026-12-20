module filter

// Caps for table output: keep the header and the first rows, list the rest.
const table_row_cap = 15
const table_line_max = 300

// table_filters returns the filters for long table output.
fn table_filters() []Filter {
	return [
		TableFilter{ name: 'docker' },
		TableFilter{ name: 'kubectl' },
		TableFilter{ name: 'gh' },
		TableFilter{ name: 'ps' },
	]
}

// TableFilter caps long columnar output from container, cluster, GitHub and
// process listings. The header and any error lines always stay.
pub struct TableFilter {
	name string
}

// label returns the short filter name recorded in stats.
pub fn (f TableFilter) label() string {
	return f.name
}

// matches reports whether argv is a listing this filter handles.
pub fn (f TableFilter) matches(argv []string) bool {
	name := command_name(argv)
	sub := cli_sub(argv)
	match f.name {
		'docker' {
			return name == 'docker' && (sub in ['ps', 'images']
				|| (sub == 'container' && cli_has_word(argv, 'ls')))
		}
		'kubectl' {
			return name == 'kubectl' && sub in ['get', 'top']
		}
		'gh' {
			return name == 'gh' && sub in ['pr', 'issue', 'run', 'release', 'workflow']
				&& cli_has_word(argv, 'list')
		}
		'ps' {
			return name == 'ps'
		}
		else {
			return false
		}
	}
}

// compress keeps the header, the first rows and every error line.
pub fn (f TableFilter) compress(raw string, argv []string) !string {
	return table_compress(raw, command_text(argv))
}

// table_is_problem reports whether a line is an error rather than a row.
fn table_is_problem(line string) bool {
	lower := line.to_lower()
	return lower.contains('error') || lower.contains('denied') || lower.contains('not found')
		|| lower.contains('failed') || lower.contains('forbidden')
}

fn table_compress(raw string, cmd string) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut header := []string{}
	mut rows := []string{}
	mut problems := []string{}
	for line in lines {
		if line.trim_space() == '' {
			continue
		}
		if table_is_problem(line) {
			problems << line
			continue
		}
		if header.len == 0 {
			header << line
			continue
		}
		rows << line
	}
	if rows.len <= table_row_cap {
		return raw
	}
	mut out := header.clone()
	for i in 0 .. table_row_cap {
		cut, _ := fs_cut_line(rows[i], table_line_max)
		out << cut
	}
	out << '... [${rows.len - table_row_cap} rows hidden, run vtok bypass ${cmd} for the full output]'
	for problem in problems {
		out << problem
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

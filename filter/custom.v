module filter

import config

// CustomFilter is one user-defined filter from config.json. It is
// deliberately literal: drop lines contain a drop string, keep lines contain
// a keep string, both case-insensitive. No expression language, no surprise.
pub struct CustomFilter {
	spec config.CustomFilterSpec
}

// label returns the configured short name recorded in stats.
pub fn (f CustomFilter) label() string {
	return f.spec.name
}

// matches reports whether argv's program is one the spec names.
pub fn (f CustomFilter) matches(argv []string) bool {
	if argv.len == 0 {
		return false
	}
	// Windows command names are case-insensitive, so compare lowered.
	name := command_name(argv).to_lower()
	for allowed in f.spec.commands {
		if allowed.to_lower() == name {
			return true
		}
	}
	return false
}

// compress drops noise, keeps signal and caps the rest.
pub fn (f CustomFilter) compress(raw string, argv []string) !string {
	return custom_compress(raw, f.spec, command_text(argv))
}

// contains_any reports whether lower contains any of needles, lowercased.
fn contains_any(lower string, needles []string) bool {
	for needle in needles {
		if needle != '' && lower.contains(needle.to_lower()) {
			return true
		}
	}
	return false
}

fn custom_compress(raw string, spec config.CustomFilterSpec, cmd string) string {
	lines := custom_clean(raw, spec)
	if lines.len == 0 {
		return raw
	}
	max := if spec.max_lines > 0 { spec.max_lines } else { 40 }
	mut keep := []bool{len: lines.len}
	mut hidden := 0
	mut signals := 0
	mut neutrals := 0
	for i, line in lines {
		lower := line.to_lower()
		// keep wins over drop, as documented: a line with both is signal.
		if contains_any(lower, spec.keep) {
			if signals < max * 4 {
				keep[i] = true
				signals++
			} else {
				hidden++
			}
			continue
		}
		if contains_any(lower, spec.drop) {
			hidden++
			continue
		}
		if neutrals < max {
			keep[i] = true
			neutrals++
		} else {
			hidden++
		}
	}
	mut out := []string{}
	for i, line in lines {
		if keep[i] {
			out << line
		}
	}
	if spec.head > 0 && out.len > spec.head {
		hidden += out.len - spec.head
		out = out[..spec.head]
	}
	if spec.tail > 0 && out.len > spec.tail {
		hidden += out.len - spec.tail
		out = out[out.len - spec.tail..]
	}
	if spec.max_line > 0 {
		mut cut := []string{}
		for line in out {
			short, _ := fs_cut_line(line, spec.max_line)
			cut << short
		}
		out = cut.clone()
	}
	// A stage can shrink the text without hiding a line (ANSI stripping, line
	// cutting), so the size guard decides, not the hidden count.
	if hidden > 0 {
		noun := if hidden == 1 { 'line' } else { 'lines' }
		out << '[vtok] ${hidden} ${noun} hidden; vtok bypass ${cmd} for full output'
	}
	mut result := out.join('\n')
	if raw.ends_with('\n') {
		result += '\n'
	}
	if result.len >= raw.len {
		return raw
	}
	return result
}

// custom_clean applies the pre-processing stages: ANSI stripping and
// consecutive-duplicate collapsing with a count.
fn custom_clean(raw string, spec config.CustomFilterSpec) []string {
	mut lines := raw.split_into_lines()
	if spec.strip_ansi {
		mut cleaned := []string{}
		for line in lines {
			cleaned << generic_strip_ansi(line).trim_right('\r')
		}
		lines = cleaned.clone()
	}
	if !spec.dedupe || lines.len == 0 {
		return lines
	}
	mut deduped := []string{}
	mut run := 1
	for i in 1 .. lines.len {
		if lines[i] == lines[i - 1] {
			run++
			continue
		}
		if run > 1 {
			deduped << '${lines[i - 1]} (x${run})'
		} else {
			deduped << lines[i - 1]
		}
		run = 1
	}
	if run > 1 {
		deduped << '${lines[lines.len - 1]} (x${run})'
	} else {
		deduped << lines[lines.len - 1]
	}
	return deduped
}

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
	lines := raw.split_into_lines()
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
		if contains_any(lower, spec.drop) {
			hidden++
			continue
		}
		if contains_any(lower, spec.keep) {
			if signals < max * 4 {
				keep[i] = true
				signals++
			} else {
				hidden++
			}
			continue
		}
		if neutrals < max {
			keep[i] = true
			neutrals++
		} else {
			hidden++
		}
	}
	if hidden == 0 {
		return raw
	}
	mut out := []string{}
	for i, line in lines {
		if keep[i] {
			out << line
		}
	}
	noun := if hidden == 1 { 'line' } else { 'lines' }
	out << '[vtok] ${hidden} ${noun} hidden; vtok bypass ${cmd} for full output'
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

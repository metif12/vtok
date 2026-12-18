module filter

// Compressed is the guarded result of one compression attempt.
pub struct Compressed {
pub:
	text    string
	label   string
	applied bool
}

// compress applies the first matching filter under the guard.
pub fn compress(argv []string, raw string) Compressed {
	return compress_with(all(), argv, raw)
}

// compress_with applies the first matching filter of fs under the guard: a
// filter that fails, returns something no smaller than the raw output, or
// returns nothing at all for non-empty input changes nothing. The exit code is
// never part of this decision - the caller passes it through untouched.
pub fn compress_with(fs []Filter, argv []string, raw string) Compressed {
	for f in fs {
		if !f.matches(argv) {
			continue
		}
		out := f.compress(raw, argv) or { return passthrough(raw) }
		if out.len >= raw.len {
			return passthrough(raw)
		}
		if out == '' && raw != '' {
			return passthrough(raw)
		}
		return Compressed{
			text:    out
			label:   f.label()
			applied: true
		}
	}
	return passthrough(raw)
}

fn passthrough(raw string) Compressed {
	return Compressed{
		text:  raw
		label: 'passthrough'
	}
}

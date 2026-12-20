module filter

import config

// Compressed is the guarded result of one compression attempt.
pub struct Compressed {
pub:
	text    string
	label   string
	applied bool
}

// compress applies the first enabled matching filter under the guard.
pub fn compress(argv []string, raw string) Compressed {
	return compress_exit(argv, raw, 0)
}

// enabled_filters returns the registered filters plus the user's custom ones,
// minus everything disabled in config. Custom filters run first so a user
// definition can override a builtin.
fn enabled_filters() []Filter {
	cfg := config.load()
	mut enabled := []Filter{}
	for spec in cfg.custom_filters {
		if !cfg.disabled(spec.name) {
			enabled << CustomFilter{
				spec: spec
			}
		}
	}
	for f in all() {
		if !cfg.disabled(f.label()) {
			enabled << f
		}
	}
	return enabled
}

// compress_exit is compress with the command's exit code available to filters
// that implement ExitAware.
pub fn compress_exit(argv []string, raw string, exit_code int) Compressed {
	return compress_with_exit(enabled_filters(), argv, raw, exit_code)
}

// compress_with applies the first matching filter of fs under the guard: a
// filter that fails, returns something no smaller than the raw output, or
// returns nothing at all for non-empty input changes nothing. The exit code is
// never part of this decision - the caller passes it through untouched.
pub fn compress_with(fs []Filter, argv []string, raw string) Compressed {
	return compress_with_exit(fs, argv, raw, 0)
}

// compress_with_exit is compress_with plus the exit code, passed only to
// filters that implement ExitAware.
pub fn compress_with_exit(fs []Filter, argv []string, raw string, exit_code int) Compressed {
	for f in fs {
		if !f.matches(argv) {
			continue
		}
		mut out := ''
		if f is ExitAware {
			out = f.compress_exit(raw, argv, exit_code) or { return passthrough(raw) }
		} else {
			out = f.compress(raw, argv) or { return passthrough(raw) }
		}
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

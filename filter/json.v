module filter

import json2

// json_max_input caps how much text the JSON filter will parse; a bigger
// blob is left alone rather than spending time and memory on it.
const json_max_input = 4 * 1024 * 1024

// JsonFilter minifies valid JSON output from jq-like commands. It is
// lossless: only whitespace is removed.
pub struct JsonFilter {}

// label returns the short filter name recorded in stats.
pub fn (f JsonFilter) label() string {
	return 'json'
}

// matches reports whether argv is a jq invocation.
pub fn (f JsonFilter) matches(argv []string) bool {
	return argv.len >= 1 && command_name(argv) == 'jq'
}

// compress minifies valid JSON; invalid or already-minimal text is returned
// unchanged. Raw output modes are left alone: their bytes are not JSON.
pub fn (f JsonFilter) compress(raw string, argv []string) !string {
	for i in 1 .. argv.len {
		arg := argv[i]
		if arg == '--raw-output' || arg == '--join-output' {
			return raw
		}
		if arg.starts_with('-') && !arg.starts_with('--') {
			for ch in arg[1..] {
				if ch == `r` || ch == `j` {
					return raw
				}
			}
		}
	}
	return json_minify(raw)
}

// json_filters returns the structured-output filters.
fn json_filters() []Filter {
	return [JsonFilter{}]
}

// json_minify returns raw without JSON whitespace, or raw when it does not
// parse or is not smaller.
pub fn json_minify(raw string) string {
	text := raw.trim_space()
	if text.len < 2 || text.len > json_max_input {
		return raw
	}
	value := json2.decode[json2.Any](text) or { return raw }
	compact := json2.encode(value)
	if compact.len >= raw.len {
		return raw
	}
	return compact + if raw.ends_with('\n') { '\n' } else { '' }
}

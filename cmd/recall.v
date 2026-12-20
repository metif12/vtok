module cmd

import cache
import json2

// LineRange is one 1-based inclusive line selection. A zero bound means the
// start or the end of the text.
struct LineRange {
	from int
	to   int
}

// RecallEnvelope is the machine readable form of one recall.
struct RecallEnvelope {
	id   string
	from int
	to   int
	text string
}

// RecallOutcome is one recall rendered, ready to print or to serve over MCP.
pub struct RecallOutcome {
pub:
	code  int
	text  string
	error bool
}

// recall prints a cached raw output, the full one or a line range, so an
// agent never has to re-run a command to see what a filter hid.
pub fn recall(args []string) !int {
	outcome := recall_render(args)
	if outcome.error {
		eprintln(outcome.text.trim_right('\n'))
	} else {
		print(outcome.text)
	}
	return outcome.code
}

// recall_render resolves the arguments against the cache without printing.
pub fn recall_render(args []string) RecallOutcome {
	mut id := ''
	mut range := LineRange{}
	mut list := false
	mut as_json := false
	mut i := 0
	for i < args.len {
		arg := args[i]
		match arg {
			'--json' {
				as_json = true
			}
			'--list' {
				list = true
			}
			'--lines' {
				if i + 1 >= args.len {
					return RecallOutcome{
						code:  2
						text:  'vtok recall: --lines needs a range like 10:20\n'
						error: true
					}
				}
				i++
				range = recall_parse_range(args[i]) or {
					return RecallOutcome{
						code:  2
						text:  "vtok recall: invalid line range '${args[i]}' (want FROM:TO)\n"
						error: true
					}
				}
			}
			'-h', '--help' {
				return RecallOutcome{
					code: 0
					text: recall_help()
				}
			}
			else {
				if arg.starts_with('-') {
					return RecallOutcome{
						code:  2
						text:  "vtok recall: unknown option '${arg}'\n"
						error: true
					}
				}
				id = arg
			}
		}
		i++
	}
	if list {
		return recall_list(as_json)
	}
	key := if id == '' {
		cache.latest_id() or {
			return RecallOutcome{
				code:  1
				text:  'vtok recall: nothing cached yet\n'
				error: true
			}
		}
	} else {
		cache.normalize(id)
	}
	text := cache.read(key) or {
		return RecallOutcome{
			code:  1
			text:  "vtok recall: no cached output '${id}'\n"
			error: true
		}
	}
	selected := cache.slice_lines(text, range.from, range.to)
	if as_json {
		return RecallOutcome{
			code: 0
			text: json2.encode(RecallEnvelope{
				id:   key
				from: range.from
				to:   range.to
				text: selected
			}, escape_unicode: true)
		}
	}
	return RecallOutcome{
		code: 0
		text: selected
	}
}

// recall_list renders the cached entries, newest last.
fn recall_list(as_json bool) RecallOutcome {
	entries := cache.list()
	if as_json {
		return RecallOutcome{
			code: 0
			text: json2.encode(entries, escape_unicode: true)
		}
	}
	if entries.len == 0 {
		return RecallOutcome{
			code: 0
			text: 'no cached output\n'
		}
	}
	mut lines := []string{}
	for e in entries {
		lines << '${e.id}  ${e.size:8} B  ${e.cmd}'
	}
	return RecallOutcome{
		code: 0
		text: lines.join('\n') + '\n'
	}
}

// recall_parse_range parses FROM:TO, where either side may be empty.
fn recall_parse_range(s string) ?LineRange {
	parts := s.split(':')
	if parts.len != 2 {
		return none
	}
	from := recall_bound(parts[0]) or { return none }
	to := recall_bound(parts[1]) or { return none }
	if from < 0 || to < 0 {
		return none
	}
	return LineRange{
		from: from
		to:   to
	}
}

// recall_bound parses one side of a range: empty is 0, otherwise digits.
fn recall_bound(s string) ?int {
	text := s.trim_space()
	if text == '' {
		return 0
	}
	for ch in text.bytes() {
		if ch < `0` || ch > `9` {
			return none
		}
	}
	return text.int()
}

fn recall_help() string {
	return 'usage: vtok recall [ID] [--lines FROM:TO] [--json] [--list]\n' +
		'\n' +
		'Prints the raw output vtok cached for a run, so a filter never\n' +
		'hides anything for good. With no ID, the newest entry is used.\n' +
		'\n' +
		'options:\n' +
		'  --lines FROM:TO  print only that 1-based line range\n' +
		'  --json           machine-readable envelope\n' +
		'  --list           list cached entries, newest last\n' +
		'  -h, --help       show this help\n'
}

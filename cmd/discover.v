module cmd

import json2
import os

// Discovered is one command found in shell history and whether vtok would
// rewrite it.
pub struct Discovered {
pub:
	command string
	count   int
	vtok    string
}

// discover_default_top caps the table when --top is not given.
const discover_default_top = 20

// discover_cmd scans shell history and reports the commands vtok could have
// compressed.
pub fn discover_cmd(args []string) !int {
	mut files := []string{}
	mut top := discover_default_top
	mut all := false
	mut as_json := false
	mut i := 0
	for i < args.len {
		arg := args[i]
		match arg {
			'--file' {
				if i + 1 >= args.len {
					eprintln('vtok discover: --file needs a path')
					return 2
				}
				i++
				files << args[i]
			}
			'--top' {
				if i + 1 >= args.len {
					eprintln('vtok discover: --top needs a number')
					return 2
				}
				i++
				top = discover_count(args[i]) or {
					eprintln("vtok discover: invalid count '${args[i]}'")
					return 2
				}
			}
			'--all' {
				all = true
			}
			'--json' {
				as_json = true
			}
			'-h', '--help' {
				discover_help()
				return 0
			}
			else {
				eprintln("vtok discover: unknown option '${arg}'")
				return 2
			}
		}
		i++
	}
	if files.len == 0 {
		files = discover_default_files()
	}
	mut text := ''
	mut read := 0
	for file in files {
		part := os.read_file(file) or { continue }
		text += part + '\n'
		read++
	}
	if read == 0 {
		eprintln('vtok discover: no shell history found (pass --file PATH)')
		return 1
	}
	items := discover_scan(text)
	selected := discover_select(items, all, top)
	if as_json {
		println(json2.encode(selected))
		return 0
	}
	println(discover_render(selected))
	return 0
}

// discover_select applies --all and --top, so text and JSON agree.
fn discover_select(items []Discovered, all bool, top int) []Discovered {
	mut selected := []Discovered{}
	for item in items {
		if selected.len >= top {
			break
		}
		if !all && item.vtok == '' {
			continue
		}
		selected << item
	}
	return selected
}

// discover_count parses the --top value: plain digits, short enough not to
// overflow an int.
fn discover_count(s string) ?int {
	if s == '' || s.len > 9 {
		return none
	}
	for ch in s.bytes() {
		if ch < `0` || ch > `9` {
			return none
		}
	}
	return s.int()
}

// discover_default_files returns the history files this host may have.
fn discover_default_files() []string {
	mut files := []string{}
	histfile := os.getenv('HISTFILE')
	if histfile != '' {
		files << histfile
	}
	home := os.home_dir()
	files << os.join_path(home, '.bash_history')
	files << os.join_path(home, '.zsh_history')
	files << os.join_path(home, '.local', 'share', 'fish', 'fish_history')
	appdata := os.getenv('APPDATA')
	if appdata != '' {
		files << os.join_path(appdata, 'Microsoft', 'Windows', 'PowerShell', 'PSReadLine',
			'ConsoleHost_history.txt')
	}
	return files
}

// discover_command extracts one command from a history line, understanding
// bash timestamps, zsh extended history and fish history.
fn discover_command(line string) string {
	trimmed := line.trim_space()
	if trimmed == '' || trimmed.starts_with('#') {
		return ''
	}
	if trimmed.starts_with(': ') {
		idx := trimmed.index(';') or { return '' }
		return trimmed[idx + 1..].trim_space()
	}
	if trimmed.starts_with('- cmd: ') {
		return trimmed[7..].trim_space()
	}
	if trimmed.starts_with('when:') || trimmed.starts_with('- when:') {
		return ''
	}
	return trimmed
}

// discover_scan counts history commands and marks the ones vtok would
// rewrite, most frequent first.
pub fn discover_scan(text string) []Discovered {
	mut counts := map[string]int{}
	for line in text.split_into_lines() {
		command := discover_command(line)
		if command == '' {
			continue
		}
		counts[command] = (counts[command] or { 0 }) + 1
	}
	mut out := []Discovered{}
	for command, count in counts {
		vtok := rewrite_command(command) or { '' }
		out << Discovered{
			command: command
			count:   count
			vtok:    vtok
		}
	}
	out.sort_with_compare(fn (a &Discovered, b &Discovered) int {
		if a.count != b.count {
			return b.count - a.count
		}
		return a.command.compare(b.command)
	})
	return out
}

// discover_render formats the scan: a header with the compressible share and
// the selected commands.
pub fn discover_render(selected []Discovered) string {
	mut total := 0
	mut compressible := 0
	for item in selected {
		total += item.count
		if item.vtok != '' {
			compressible += item.count
		}
	}
	pct := if total == 0 { 0.0 } else { f64(compressible) * 100.0 / f64(total) }
	mut lines := []string{}
	lines << 'discover: ${total} commands shown, ${compressible} compressible (${pct:.1f}%)'
	for item in selected {
		lines << '  ${item.count:6}  ${item.command}'
	}
	if selected.len == 0 {
		lines << '  (nothing vtok would rewrite)'
	}
	return lines.join('\n')
}

fn discover_help() {
	println('usage: vtok discover [--file PATH]... [--top N] [--all] [--json]')
	println('')
	println('Scans shell history and reports the commands vtok could compress.')
	println('With no --file, bash, zsh, fish and PowerShell history are read.')
}

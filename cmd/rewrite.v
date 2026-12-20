module cmd

import filter
import strings

// split_backslash_escapes reports whether a backslash escapes the next
// character. On Windows the shells vtok rewrites for (PowerShell, cmd) treat
// it as a path separator, so `C:\v\v.exe` must survive intact.
fn split_backslash_escapes() bool {
	$if windows {
		return false
	} $else {
		return true
	}
}

// split_command splits a shell command string into words, honoring single and
// double quotes and backslash escapes. `simple` is false when the string uses
// anything a shell would interpret beyond plain words (pipes, redirects,
// command separators, substitutions), because such a command cannot be safely
// prefixed as a whole.
pub fn split_command(s string) ([]string, bool) {
	mut tokens := []string{}
	mut cur := strings.new_builder(64)
	mut quote := u8(0)
	mut escaped := false
	mut simple := true
	for ch in s.bytes() {
		if escaped {
			cur.write_u8(ch)
			escaped = false
			continue
		}
		if ch == `\\` && quote != `'` && split_backslash_escapes() {
			escaped = true
			continue
		}
		if quote != 0 {
			if ch == quote {
				quote = 0
			} else {
				if ch == `$` && quote == `"` {
					simple = false
				}
				cur.write_u8(ch)
			}
			continue
		}
		match ch {
			`'`, `"` {
				quote = ch
				continue
			}
			` `, `\t` {
				if cur.len > 0 {
					tokens << cur.str()
					cur = strings.new_builder(64)
				}
				continue
			}
			`\r`, `\n` {
				// A newline outside quotes starts another command; prefixing
				// only the first one would change what the rest of the line does.
				simple = false
				if cur.len > 0 {
					tokens << cur.str()
					cur = strings.new_builder(64)
				}
				continue
			}
			`|`, `&`, `;`, `<`, `>`, `(`, `)`, `\``, `$` {
				simple = false
			}
			else {}
		}
		cur.write_u8(ch)
	}
	if cur.len > 0 {
		tokens << cur.str()
	}
	if quote != 0 || escaped {
		// An unclosed quote or a trailing escape is not a complete command.
		simple = false
	}
	return tokens, simple
}

// Segment is one part of a compound command line: either command text or a
// separator run such as "&&" or "|".
struct Segment {
	text string
	sep  bool
}

// split_segments cuts a command line at top-level separators, keeping quotes
// intact. It returns none for constructs that cannot be segmented safely:
// subshells, command substitutions and unclosed quotes.
fn split_segments(s string) ?[]Segment {
	mut segments := []Segment{}
	mut cur := ''
	mut quote := u8(0)
	mut escaped := false
	mut i := 0
	for i < s.len {
		ch := s[i]
		if escaped {
			cur += s[i..i + 1]
			escaped = false
			i++
			continue
		}
		if ch == `\\` && quote != `'` && split_backslash_escapes() {
			cur += s[i..i + 1]
			escaped = true
			i++
			continue
		}
		if quote != 0 {
			cur += s[i..i + 1]
			if ch == quote {
				quote = 0
			}
			i++
			continue
		}
		if ch == `'` || ch == `"` {
			quote = ch
			cur += s[i..i + 1]
			i++
			continue
		}
		if ch == 96 || ch == `(` || ch == `)` || ch == `$` {
			return none
		}
		// `&` inside a redirect (2>&1, &>file) is not a command separator.
		redirect_amp := ch == `&` && ((i > 0 && (s[i - 1] == `>` || s[i - 1] == `<`))
			|| (i + 1 < s.len && s[i + 1] == `>`))
		if (ch == `&` || ch == `|` || ch == `;` || ch == `\n` || ch == `\r`) && !redirect_amp {
			mut sep := ''
			for i < s.len && (s[i] == `&` || s[i] == `|` || s[i] == `;` || s[i] == `\n`
				|| s[i] == `\r`) {
				sep += s[i..i + 1]
				i++
			}
			segments << Segment{
				text: cur
			}
			segments << Segment{
				text: sep
				sep:  true
			}
			cur = ''
			continue
		}
		cur += s[i..i + 1]
		i++
	}
	if quote != 0 || escaped {
		return none
	}
	segments << Segment{
		text: cur
	}
	return segments
}

// rewrite_compound rewrites each simple segment of a compound command, so
// `cd src && v test` becomes `cd src && vtok v test`. It returns none when no
// segment changed.
fn rewrite_compound(command string) ?string {
	segments := split_segments(command) or { return none }
	mut out := []string{}
	mut changed := false
	for segment in segments {
		if segment.sep || segment.text.trim_space() == '' {
			out << segment.text
			continue
		}
		tokens, simple := split_command(segment.text)
		if simple && tokens.len > 0 && tokens[0] != 'vtok' && tokens[0] != 'vtok.exe'
			&& filter.wants(tokens) {
			lead := segment.text.len - segment.text.trim_left(' \t').len
			out << segment.text[..lead] + 'vtok ' + segment.text[lead..]
			changed = true
		} else {
			out << segment.text
		}
	}
	if !changed {
		return none
	}
	return out.join('')
}

// rewrite_command returns the command prefixed with `vtok ` when vtok has a
// filter for it, or none when it should run as typed. Compound commands are
// rewritten one safe segment at a time.
pub fn rewrite_command(command string) ?string {
	original := command.trim_space()
	if original == '' {
		return none
	}
	tokens, simple := split_command(original)
	if !simple {
		return rewrite_compound(original)
	}
	if tokens.len == 0 || tokens[0] == 'vtok' || tokens[0] == 'vtok.exe' {
		return none
	}
	if !filter.wants(tokens) {
		return none
	}
	return 'vtok ' + original
}

// rewrite implements `vtok rewrite <command>`: it prints the rewritten
// command and exits 0, or prints nothing and exits 1, like rtk.
pub fn rewrite(args []string) !int {
	argv := if args.len > 0 && args[0] == '--' { args[1..] } else { args }
	command := argv.join(' ')
	rewritten := rewrite_command(command) or { return 1 }
	println(rewritten)
	return 0
}

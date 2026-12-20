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

// rewrite_command returns the command prefixed with `vtok ` when vtok has a
// filter for it, or none when it should run as typed.
pub fn rewrite_command(command string) ?string {
	original := command.trim_space()
	if original == '' {
		return none
	}
	tokens, simple := split_command(original)
	if !simple || tokens.len == 0 {
		return none
	}
	if tokens[0] == 'vtok' || tokens[0] == 'vtok.exe' {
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

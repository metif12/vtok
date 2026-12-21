module filter

const git_status_path_cap = 40
const git_diff_hunk_cap = 60
const git_branch_cap = 40

// git_filters returns the filters for git commands.
fn git_filters() []Filter {
	mut fs := []Filter{}
	fs << GitStatusFilter{}
	fs << GitLogFilter{}
	fs << GitShowFilter{}
	fs << GitDiffFilter{}
	fs << GitBranchFilter{}
	return fs
}

// git_subcommand returns the git subcommand, skipping global options and the
// values some of them take (`git -C sub status`, `git --no-pager diff`).
fn git_subcommand(argv []string) string {
	mut i := 1
	for i < argv.len {
		arg := argv[i]
		if arg == '-C' || arg == '-c' || arg == '--git-dir' || arg == '--work-tree'
			|| arg == '--namespace' || arg == '--exec-path' || arg == '--config-env'
			|| arg == '--super-prefix' || arg == '--attr-source' {
			i += 2
			continue
		}
		if arg.starts_with('-') {
			i++
			continue
		}
		return arg
	}
	return ''
}

struct GitStatusEntry {
	group string
	state string
	path  string
}

// GitStatusFilter compresses `git status` into state groups with counts.
pub struct GitStatusFilter {}

// label returns the short filter name recorded in stats.
pub fn (f GitStatusFilter) label() string {
	return 'git-status'
}

// matches reports whether argv is `git status`.
pub fn (f GitStatusFilter) matches(argv []string) bool {
	return command_name(argv) == 'git' && git_subcommand(argv) == 'status'
}

// compress reduces the long `git status` format; short/porcelain output is
// already compact and comes back unchanged.
pub fn (f GitStatusFilter) compress(raw string, argv []string) !string {
	return git_compress_status(raw, command_text(argv))
}

fn git_compress_status(raw string, cmd string) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut long_format := false
	for line in lines {
		if line.starts_with('On branch ') || line.starts_with('HEAD detached ')
			|| line == 'Changes to be committed:' || line == 'Changes not staged for commit:'
			|| line == 'Untracked files:' || line == 'Unmerged paths:' {
			long_format = true
			break
		}
	}
	if !long_format {
		return raw
	}
	mut head := []string{}
	mut entries := []GitStatusEntry{}
	mut hidden := 0
	mut group := ''
	for line in lines {
		if git_is_status_head(line) {
			head << line
			continue
		}
		if line == 'Changes to be committed:' {
			group = 'staged'
			continue
		}
		if line == 'Changes not staged for commit:' {
			group = 'unstaged'
			continue
		}
		if line == 'Untracked files:' {
			group = 'untracked'
			continue
		}
		if line == 'Ignored files:' {
			group = 'ignored'
			continue
		}
		if line == 'Unmerged paths:' {
			group = 'unmerged'
			continue
		}
		trimmed := line.trim_space()
		if trimmed == '' || trimmed.starts_with('(') {
			hidden++
			continue
		}
		if group != '' {
			if e := git_parse_status_entry(group, line) {
				entries << e
				continue
			}
		}
		hidden++
	}
	if entries.len == 0 {
		return raw
	}
	mut out := head.clone()
	for g in ['staged', 'unstaged', 'unmerged', 'untracked', 'ignored'] {
		mut count := 0
		for e in entries {
			if e.group == g {
				count++
			}
		}
		if count == 0 {
			continue
		}
		out << '${g}: ${count}'
		mut shown := 0
		for e in entries {
			if e.group != g {
				continue
			}
			if shown >= git_status_path_cap {
				hidden++
				continue
			}
			out << git_status_entry_line(e)
			shown++
		}
	}
	if hidden > 0 {
		out << git_hidden_note(cmd, hidden)
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

fn git_is_status_head(line string) bool {
	return line.starts_with('On branch ') || line.starts_with('HEAD detached ')
		|| line.starts_with('Your branch ') || line.starts_with('You are currently ')
		|| line == 'No commits yet' || line == 'Initial commit'
}

fn git_parse_status_entry(group string, line string) ?GitStatusEntry {
	s := line.trim_left(' \t')
	if s == '' {
		return none
	}
	if group == 'untracked' || group == 'ignored' {
		return GitStatusEntry{
			group: group
			state: group
			path:  s
		}
	}
	idx := s.index(':') or { return none }
	if idx <= 0 {
		return none
	}
	state := s[..idx].trim_space()
	path := s[idx + 1..].trim_space()
	if state == '' || path == '' {
		return none
	}
	return GitStatusEntry{
		group: group
		state: state
		path:  path
	}
}

fn git_status_entry_line(e GitStatusEntry) string {
	if e.state == e.group {
		return '  ' + e.path
	}
	mut line := '  ' + e.state
	for line.len < 11 {
		line += ' '
	}
	return line + ' ' + e.path
}

// GitLogFilter compresses `git log` to one line per commit.
pub struct GitLogFilter {}

// label returns the short filter name recorded in stats.
pub fn (f GitLogFilter) label() string {
	return 'git-log'
}

// matches reports whether argv is `git log`.
pub fn (f GitLogFilter) matches(argv []string) bool {
	return command_name(argv) == 'git' && git_subcommand(argv) == 'log'
}

// compress keeps the hash and subject of every commit and drops author,
// date, body and stat lines.
pub fn (f GitLogFilter) compress(raw string, argv []string) !string {
	return git_compress_log(raw, command_text(argv))
}

fn git_compress_log(raw string, cmd string) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut out := []string{}
	mut hidden := 0
	mut hash := ''
	mut subject := ''
	mut in_message := false
	mut have_commit := false
	mut saw_commit := false
	for line in lines {
		if h := git_commit_hash(line) {
			if have_commit {
				out << git_log_line(hash, subject)
			}
			hash = h
			subject = ''
			in_message = false
			have_commit = true
			saw_commit = true
			continue
		}
		if !have_commit {
			hidden++
			continue
		}
		trimmed := line.trim_space()
		if in_message {
			if subject == '' && trimmed != '' {
				// The subject is printed, so it is not hidden.
				subject = trimmed
				continue
			}
		} else if trimmed == '' {
			in_message = true
		}
		hidden++
	}
	if have_commit {
		out << git_log_line(hash, subject)
	}
	if !saw_commit || out.len == 0 {
		return raw
	}
	if hidden > 0 {
		out << git_hidden_note(cmd, hidden)
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

fn git_commit_hash(line string) ?string {
	idx := line.index('commit ') or { return none }
	prefix := line[..idx]
	if idx > 0 {
		if !prefix.contains('*') && !prefix.contains('|') {
			return none
		}
		if prefix.trim_left(' *|/\\_.-') != '' {
			return none
		}
	}
	rest := line[idx + 7..].trim_space()
	candidate := rest.split(' ')[0]
	if !git_is_hex(candidate) {
		return none
	}
	return candidate
}

fn git_is_hex(s string) bool {
	if s.len < 4 {
		return false
	}
	for c in s.bytes() {
		if !(c.is_digit() || (c >= `a` && c <= `f`) || (c >= `A` && c <= `F`)) {
			return false
		}
	}
	return true
}

fn git_log_line(hash string, subject string) string {
	short := if hash.len > 7 { hash[..7] } else { hash }
	if subject == '' {
		return short
	}
	return '${short} ${subject}'
}

// GitDiffFilter compresses `git diff`: file and hunk headers stay, context
// lines are dropped and long hunks are capped.
pub struct GitDiffFilter {}

// label returns the short filter name recorded in stats.
pub fn (f GitDiffFilter) label() string {
	return 'git-diff'
}

// matches reports whether argv is `git diff`.
pub fn (f GitDiffFilter) matches(argv []string) bool {
	return command_name(argv) == 'git' && git_subcommand(argv) == 'diff'
}

// compress keeps changed lines up to a cap per hunk and drops context lines.
pub fn (f GitDiffFilter) compress(raw string, argv []string) !string {
	return git_compress_diff(raw, command_text(argv))
}

fn git_compress_diff(raw string, cmd string) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut out := []string{}
	mut hidden := 0
	mut in_hunk := false
	mut hunk_kept := 0
	mut saw_hunk := false
	for line in lines {
		if line.starts_with('diff --git ') {
			in_hunk = false
			hunk_kept = 0
			out << line
			continue
		}
		if line.starts_with('@@') {
			in_hunk = true
			hunk_kept = 0
			saw_hunk = true
			out << line
			continue
		}
		if !in_hunk {
			if git_is_diff_meta(line) {
				out << line
			} else {
				hidden++
			}
			continue
		}
		if line.starts_with('+') || line.starts_with('-') {
			if hunk_kept < git_diff_hunk_cap {
				out << line
				hunk_kept++
			} else {
				hidden++
			}
			continue
		}
		if line.starts_with('\\') {
			out << line
			continue
		}
		hidden++
	}
	if !saw_hunk {
		return raw
	}
	if hidden > 0 {
		out << git_hidden_note(cmd, hidden)
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

fn git_is_diff_meta(line string) bool {
	prefixes := ['new file mode ', 'deleted file mode ', 'rename from ', 'rename to ', 'copy from ',
		'copy to ', 'old mode ', 'new mode ', 'Binary files ']
	for prefix in prefixes {
		if line.starts_with(prefix) {
			return true
		}
	}
	return false
}

fn git_hidden_note(cmd string, hidden int) string {
	noun := if hidden == 1 { 'line' } else { 'lines' }
	return '[vtok] ${hidden} ${noun} hidden; vtok bypass ${cmd} for full output'
}

// GitShowFilter compresses `git show`: the commit header stays, the diff is
// reduced like `git diff` and long hunks are capped.
pub struct GitShowFilter {}

// label returns the short filter name recorded in stats.
pub fn (f GitShowFilter) label() string {
	return 'git-show'
}

// matches reports whether argv is `git show`.
pub fn (f GitShowFilter) matches(argv []string) bool {
	return command_name(argv) == 'git' && git_subcommand(argv) == 'show'
}

// compress keeps the commit line, author and subject, then the changed lines.
pub fn (f GitShowFilter) compress(raw string, argv []string) !string {
	return git_compress_show(raw, command_text(argv))
}

// GitBranchFilter caps a long `git branch` list but always keeps the current
// branch, marked with `*`.
pub struct GitBranchFilter {}

// label returns the short filter name recorded in stats.
pub fn (f GitBranchFilter) label() string {
	return 'git-branch'
}

// matches reports whether argv is `git branch`.
pub fn (f GitBranchFilter) matches(argv []string) bool {
	return command_name(argv) == 'git' && git_subcommand(argv) == 'branch'
}

// compress keeps the first branches and the current one.
pub fn (f GitBranchFilter) compress(raw string, argv []string) !string {
	return git_compress_branch(raw, command_text(argv))
}

fn git_compress_branch(raw string, cmd string) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut out := []string{}
	mut hidden := 0
	for line in lines {
		if line.trim_space() == '' {
			continue
		}
		if out.len >= git_branch_cap && !line.starts_with('* ') {
			hidden++
			continue
		}
		out << line
	}
	if hidden == 0 {
		return raw
	}
	out << '[vtok] ${hidden} branches hidden; vtok bypass ${cmd} for full output'
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

fn git_compress_show(raw string, cmd string) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut out := []string{}
	mut hidden := 0
	mut in_diff := false
	mut hunk_kept := 0
	mut saw_commit := false
	for line in lines {
		if line.starts_with('commit ') {
			saw_commit = true
			in_diff = false
			out << line
			continue
		}
		if line.starts_with('diff --git ') {
			in_diff = true
			hunk_kept = 0
			out << line
			continue
		}
		if line.starts_with('@@') {
			in_diff = true
			hunk_kept = 0
			out << line
			continue
		}
		if !in_diff {
			if line.starts_with('Author:') || line.starts_with('Merge:') {
				out << line
			} else if line.starts_with('Date:') || line.trim_space() == '' {
				hidden++
			} else {
				out << line
			}
			continue
		}
		if line.starts_with('+') || line.starts_with('-') {
			if hunk_kept < git_diff_hunk_cap {
				out << line
				hunk_kept++
			} else {
				hidden++
			}
			continue
		}
		if line.starts_with('\\') {
			out << line
			continue
		}
		hidden++
	}
	if !saw_commit {
		return raw
	}
	if hidden > 0 {
		out << git_hidden_note(cmd, hidden)
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}

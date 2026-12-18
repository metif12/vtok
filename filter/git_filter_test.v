module filter

const git_status_raw = $embed_file('fixtures/git/status.txt').to_string()
const git_status_want = $embed_file('fixtures/git/status.expected.txt').to_string()
const git_status_short_raw = $embed_file('fixtures/git/status_short.txt').to_string()
const git_log_raw = $embed_file('fixtures/git/log.txt').to_string()
const git_log_want = $embed_file('fixtures/git/log.expected.txt').to_string()
const git_log_stat_raw = $embed_file('fixtures/git/log_stat.txt').to_string()
const git_log_stat_want = $embed_file('fixtures/git/log_stat.expected.txt').to_string()
const git_log_oneline_raw = $embed_file('fixtures/git/log_oneline.txt').to_string()
const git_diff_raw = $embed_file('fixtures/git/diff.txt').to_string()
const git_diff_want = $embed_file('fixtures/git/diff.expected.txt').to_string()
const git_diff_cached_raw = $embed_file('fixtures/git/diff_cached.txt').to_string()
const git_diff_cached_want = $embed_file('fixtures/git/diff_cached.expected.txt').to_string()
const git_diff_big_raw = $embed_file('fixtures/git/diff_big.txt').to_string()
const git_diff_big_want = $embed_file('fixtures/git/diff_big.expected.txt').to_string()

fn test_git_status_golden() {
	got := GitStatusFilter{}.compress(git_status_raw, ['git', 'status'])!
	assert got == git_status_want
	assert got.len < git_status_raw.len
}

fn test_git_status_short_is_passthrough() {
	got := GitStatusFilter{}.compress(git_status_short_raw, ['git', 'status'])!
	assert got == git_status_short_raw
}

fn test_git_log_golden() {
	got := GitLogFilter{}.compress(git_log_raw, ['git', 'log'])!
	assert got == git_log_want
	assert got.len < git_log_raw.len
}

fn test_git_log_stat_golden() {
	got := GitLogFilter{}.compress(git_log_stat_raw, ['git', 'log'])!
	assert got == git_log_stat_want
	assert got.len < git_log_stat_raw.len
}

fn test_git_log_oneline_is_passthrough() {
	got := GitLogFilter{}.compress(git_log_oneline_raw, ['git', 'log'])!
	assert got == git_log_oneline_raw
}

fn test_git_diff_golden() {
	got := GitDiffFilter{}.compress(git_diff_raw, ['git', 'diff'])!
	assert got == git_diff_want
	assert got.len < git_diff_raw.len
}

fn test_git_diff_cached_golden() {
	got := GitDiffFilter{}.compress(git_diff_cached_raw, ['git', 'diff'])!
	assert got == git_diff_cached_want
	assert got.len < git_diff_cached_raw.len
}

fn test_git_diff_big_is_capped() {
	got := GitDiffFilter{}.compress(git_diff_big_raw, ['git', 'diff'])!
	assert got == git_diff_big_want
	assert got.len < git_diff_big_raw.len
	assert got.contains('vtok bypass git diff')
}

fn test_git_diff_hint_keeps_the_arguments() {
	got := GitDiffFilter{}.compress(git_diff_big_raw, ['git', 'diff', 'HEAD~1', 'HEAD', '--',
		'README.md'])!
	assert got.contains('vtok bypass git diff HEAD~1 HEAD -- README.md for full output')
}

fn test_git_filters_leave_garbage_alone() {
	garbage := 'not a git output at all\nsecond line'
	assert GitStatusFilter{}.compress(garbage, ['git', 'status'])! == garbage
	assert GitLogFilter{}.compress(garbage, ['git', 'log'])! == garbage
	assert GitDiffFilter{}.compress(garbage, ['git', 'diff'])! == garbage
	assert GitStatusFilter{}.compress('', ['git', 'status'])! == ''
	assert GitLogFilter{}.compress('', ['git', 'log'])! == ''
	assert GitDiffFilter{}.compress('', ['git', 'diff'])! == ''
}

fn test_git_filters_accept_crlf() {
	crlf := git_status_raw.replace('\n', '\r\n')
	assert GitStatusFilter{}.compress(crlf, ['git', 'status'])! == git_status_want
	log_crlf := git_log_raw.replace('\n', '\r\n')
	assert GitLogFilter{}.compress(log_crlf, ['git', 'log'])! == git_log_want
	diff_crlf := git_diff_raw.replace('\n', '\r\n')
	assert GitDiffFilter{}.compress(diff_crlf, ['git', 'diff'])! == git_diff_want
}

fn test_git_filters_match_argv() {
	assert GitStatusFilter{}.matches(['git', 'status'])
	assert GitStatusFilter{}.matches(['C:\\bin\\git.exe', 'status', '--short'])
	assert !GitStatusFilter{}.matches(['git', 'log'])
	assert !GitStatusFilter{}.matches(['git'])
	assert GitLogFilter{}.matches(['git', 'log', '--oneline'])
	assert !GitLogFilter{}.matches(['ls'])
	assert GitDiffFilter{}.matches(['git', 'diff', '--cached'])
	assert !GitDiffFilter{}.matches(['git', 'status'])
}

fn test_git_filters_match_through_global_options() {
	assert GitStatusFilter{}.matches(['git', '-C', 'sub', 'status'])
	assert GitStatusFilter{}.matches(['git', '--no-pager', 'status'])
	assert GitLogFilter{}.matches(['git', '--no-pager', 'log', '-1'])
	assert GitDiffFilter{}.matches(['git', '-c', 'core.pager=cat', 'diff'])
	assert !GitDiffFilter{}.matches(['git', 'status'])
}

fn test_git_filters_registered() {
	mut labels := []string{}
	for f in all() {
		labels << f.label()
	}
	for want in ['git-status', 'git-log', 'git-diff'] {
		assert want in labels
	}
}

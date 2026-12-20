module filter

fn test_git_show_compresses() {
	raw := [
		'commit 0123456789abcdef',
		'Author: A U Thor <a@example.com>',
		'Date:   Mon Jan 1 00:00:00 2026 +0000',
		'',
		'    add a feature',
		'',
		'diff --git a/a.v b/a.v',
		'index 111..222 100644',
		'--- a/a.v',
		'+++ b/a.v',
		'@@ -1,3 +1,4 @@',
		' context',
		'+added one',
		'-removed one',
		' context two',
	].join('\n') + '\n'
	got := GitShowFilter{}.compress(raw, ['git', 'show', 'HEAD'])!
	assert got.contains('commit 0123456789abcdef')
	assert got.contains('Author: A U Thor')
	assert got.contains('add a feature')
	assert got.contains('+added one')
	assert !got.contains('Date:')
	assert got.contains('vtok bypass git show HEAD')
	assert got.len < raw.len
}

fn test_git_show_without_commit_is_passthrough() {
	raw := 'just a file content\nsecond line\n'
	assert GitShowFilter{}.compress(raw, ['git', 'show', 'HEAD:a.v'])! == raw
}

fn test_git_show_matches_only_show() {
	assert GitShowFilter{}.matches(['git', 'show'])
	assert GitShowFilter{}.matches(['git', '--no-pager', 'show', 'HEAD'])
	assert !GitShowFilter{}.matches(['git', 'log'])
}

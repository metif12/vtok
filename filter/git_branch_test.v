module filter

fn test_git_branch_matches() {
	assert GitBranchFilter{}.matches(['git', 'branch'])
	assert GitBranchFilter{}.matches(['git', 'branch', '-a'])
	assert !GitBranchFilter{}.matches(['git', 'log'])
}

fn test_git_branch_short_output_is_left_alone() {
	raw := '* main\n  dev\n'
	assert GitBranchFilter{}.compress(raw, ['git', 'branch'])! == raw
}

fn test_git_branch_caps_but_keeps_current() {
	mut raw := ''
	for i in 0 .. 50 {
		raw += '  branch_${i}\n'
	}
	raw += '* main\n'
	got := GitBranchFilter{}.compress(raw, ['git', 'branch'])!
	assert got.contains('* main')
	assert got.contains('branch_0')
	assert !got.contains('branch_40')
	assert got.contains('10 branches hidden')
	assert got.contains('vtok bypass git branch')
}

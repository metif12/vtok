module filter

const fs_ls_raw = $embed_file('fixtures/fs/ls.txt').to_string()
const fs_ls_plain_many_raw = $embed_file('fixtures/fs/ls_plain_many.txt').to_string()
const fs_ls_plain_many_want = $embed_file('fixtures/fs/ls_plain_many.expected.txt').to_string()
const fs_ls_recursive_raw = $embed_file('fixtures/fs/ls_recursive.txt').to_string()
const fs_ls_recursive_want = $embed_file('fixtures/fs/ls_recursive.expected.txt').to_string()
const fs_ls_long_raw = $embed_file('fixtures/fs/ls_long.txt').to_string()
const fs_ls_long_want = $embed_file('fixtures/fs/ls_long.expected.txt').to_string()
const fs_grep_raw = $embed_file('fixtures/fs/grep.txt').to_string()
const fs_grep_want = $embed_file('fixtures/fs/grep.expected.txt').to_string()
const fs_rg_raw = $embed_file('fixtures/fs/rg.txt').to_string()
const fs_rg_want = $embed_file('fixtures/fs/rg.expected.txt').to_string()
const fs_cat_short_raw = $embed_file('fixtures/fs/cat_short.txt').to_string()
const fs_cat_long_raw = $embed_file('fixtures/fs/cat_long.txt').to_string()
const fs_cat_long_want = $embed_file('fixtures/fs/cat_long.expected.txt').to_string()
const fs_head_raw = $embed_file('fixtures/fs/head.txt').to_string()
const fs_head_long_raw = $embed_file('fixtures/fs/head_long.txt').to_string()
const fs_head_long_want = $embed_file('fixtures/fs/head_long.expected.txt').to_string()
const fs_tail_long_raw = $embed_file('fixtures/fs/tail_long.txt').to_string()
const fs_tail_long_want = $embed_file('fixtures/fs/tail_long.expected.txt').to_string()

fn test_ls_plain_is_passthrough() {
	got := LsFilter{}.compress(fs_ls_raw, ['ls'])!
	assert got == fs_ls_raw
}

fn test_ls_plain_many_keeps_the_names() {
	got := LsFilter{}.compress(fs_ls_plain_many_raw, ['ls'])!
	assert got == fs_ls_plain_many_want
	assert got.len < fs_ls_plain_many_raw.len
	assert got.contains('folder_1 folder_10')
	assert got.contains('... 20 more')
}

fn test_ls_plain_short_is_left_alone() {
	raw := 'a.txt\nb.txt\nc.txt\n'
	assert LsFilter{}.compress(raw, ['ls'])! == raw
}

fn test_ls_plain_hint_keeps_the_arguments() {
	got := LsFilter{}.compress(fs_ls_plain_many_raw, ['ls', '-a', '-1'])!
	assert got.contains('vtok bypass ls -a -1 for full output')
}

fn test_ls_recursive_golden() {
	got := LsFilter{}.compress(fs_ls_recursive_raw, ['ls', '-R'])!
	assert got == fs_ls_recursive_want
	assert got.len < fs_ls_recursive_raw.len
}

fn test_ls_long_golden() {
	got := LsFilter{}.compress(fs_ls_long_raw, ['ls', '-l'])!
	assert got == fs_ls_long_want
	assert got.len < fs_ls_long_raw.len
}

fn test_grep_golden() {
	got := SearchFilter{ name: 'grep' }.compress(fs_grep_raw, ['grep'])!
	assert got == fs_grep_want
	assert got.len < fs_grep_raw.len
}

fn test_rg_golden() {
	got := SearchFilter{ name: 'rg' }.compress(fs_rg_raw, ['rg'])!
	assert got == fs_rg_want
	assert got.len < fs_rg_raw.len
}

fn test_cat_short_is_passthrough() {
	got := CatFilter{}.compress(fs_cat_short_raw, ['cat', 'short.txt'])!
	assert got == fs_cat_short_raw
}

fn test_cat_long_is_windowed() {
	got := CatFilter{}.compress(fs_cat_long_raw, ['cat'])!
	assert got == fs_cat_long_want
	assert got.len < fs_cat_long_raw.len
}

fn test_head_short_is_passthrough() {
	got := HeadFilter{}.compress(fs_head_raw, ['head'])!
	assert got == fs_head_raw
}

fn test_head_long_is_windowed() {
	got := HeadFilter{}.compress(fs_head_long_raw, ['head'])!
	assert got == fs_head_long_want
	assert got.len < fs_head_long_raw.len
}

fn test_tail_long_is_windowed() {
	got := TailFilter{}.compress(fs_tail_long_raw, ['tail'])!
	assert got == fs_tail_long_want
	assert got.len < fs_tail_long_raw.len
}

fn test_search_cuts_long_lines() {
	long := 'x'.repeat(400)
	raw := 'src/a.v:7:${long}\nsrc/a.v:9:short'
	got := SearchFilter{ name: 'grep' }.compress(raw, ['grep'])!
	assert got.contains('src/a.v (2)')
	assert got.contains('7: ' + 'x'.repeat(160) + '...')
	assert got.contains('9: short')
	assert got.contains('1 long line cut; vtok bypass grep for full output')
}

fn test_search_cut_never_splits_a_rune() {
	raw := 'src/a.v:1:' + 'é'.repeat(200)
	got := SearchFilter{ name: 'grep' }.compress(raw, ['grep'])!
	assert got.contains('é'.repeat(80) + '...')
	assert !got.contains('é'.repeat(81))
}

fn test_search_without_file_names_is_passthrough() {
	raw := '12:first line\n14:second line'
	assert SearchFilter{ name: 'grep' }.compress(raw, ['grep'])! == raw
}

fn test_fs_filters_leave_garbage_alone() {
	garbage := '?? what is this\nrandom'
	assert LsFilter{}.compress(garbage, ['ls'])! == garbage
	assert SearchFilter{ name: 'grep' }.compress(garbage, ['grep'])! == garbage
	assert SearchFilter{ name: 'rg' }.compress(garbage, ['rg'])! == garbage
	assert CatFilter{}.compress(garbage, ['cat'])! == garbage
	assert HeadFilter{}.compress(garbage, ['head'])! == garbage
	assert TailFilter{}.compress(garbage, ['tail'])! == garbage
	assert LsFilter{}.compress('', ['ls'])! == ''
	assert SearchFilter{ name: 'grep' }.compress('', ['grep'])! == ''
	assert CatFilter{}.compress('', ['cat'])! == ''
}

fn test_fs_filters_accept_crlf() {
	assert LsFilter{}.compress(fs_ls_recursive_raw.replace('\n', '\r\n'), ['ls', '-R'])! == fs_ls_recursive_want
	assert SearchFilter{ name: 'grep' }.compress(fs_grep_raw.replace('\n', '\r\n'), ['grep'])! == fs_grep_want
	assert CatFilter{}.compress(fs_cat_long_raw.replace('\n', '\r\n'), ['cat'])! == fs_cat_long_want
}

fn test_fs_filters_match_argv() {
	assert LsFilter{}.matches(['ls'])
	assert LsFilter{}.matches(['C:\\bin\\ls.exe', '-R'])
	assert LsFilter{}.matches(['dir'])
	assert !LsFilter{}.matches(['echo'])
	assert SearchFilter{ name: 'grep' }.matches(['grep', '-rn', 'fn '])
	assert SearchFilter{ name: 'rg' }.matches(['rg.exe', 'pattern'])
	assert !SearchFilter{ name: 'grep' }.matches(['rg'])
	assert CatFilter{}.matches(['cat', 'file'])
	assert HeadFilter{}.matches(['head', '-n', '5'])
	assert TailFilter{}.matches(['tail', '-f', 'log'])
	assert !CatFilter{}.matches(['bat'])
}

fn test_fs_filters_registered() {
	mut labels := []string{}
	for f in all() {
		labels << f.label()
	}
	for want in ['ls', 'grep', 'rg', 'cat', 'head', 'tail'] {
		assert want in labels
	}
}

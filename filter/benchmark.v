module filter

// Golden fixture pairs, embedded once: the benchmark test and the
// `vtok benchmark` command both read them from benchmark_results().

const bench_ls_plain_raw = $embed_file('fixtures/fs/ls_plain_many.txt').to_string()
const bench_ls_plain_want = $embed_file('fixtures/fs/ls_plain_many.expected.txt').to_string()
const bench_ls_recursive_raw = $embed_file('fixtures/fs/ls_recursive.txt').to_string()
const bench_ls_recursive_want = $embed_file('fixtures/fs/ls_recursive.expected.txt').to_string()
const bench_ls_long_raw = $embed_file('fixtures/fs/ls_long.txt').to_string()
const bench_ls_long_want = $embed_file('fixtures/fs/ls_long.expected.txt').to_string()
const bench_grep_raw = $embed_file('fixtures/fs/grep.txt').to_string()
const bench_grep_want = $embed_file('fixtures/fs/grep.expected.txt').to_string()
const bench_rg_raw = $embed_file('fixtures/fs/rg.txt').to_string()
const bench_rg_want = $embed_file('fixtures/fs/rg.expected.txt').to_string()
const bench_cat_raw = $embed_file('fixtures/fs/cat_long.txt').to_string()
const bench_cat_want = $embed_file('fixtures/fs/cat_long.expected.txt').to_string()
const bench_head_raw = $embed_file('fixtures/fs/head_long.txt').to_string()
const bench_head_want = $embed_file('fixtures/fs/head_long.expected.txt').to_string()
const bench_tail_raw = $embed_file('fixtures/fs/tail_long.txt').to_string()
const bench_tail_want = $embed_file('fixtures/fs/tail_long.expected.txt').to_string()
const bench_diff_raw = $embed_file('fixtures/git/diff.txt').to_string()
const bench_diff_want = $embed_file('fixtures/git/diff.expected.txt').to_string()
const bench_diff_big_raw = $embed_file('fixtures/git/diff_big.txt').to_string()
const bench_diff_big_want = $embed_file('fixtures/git/diff_big.expected.txt').to_string()
const bench_diff_cached_raw = $embed_file('fixtures/git/diff_cached.txt').to_string()
const bench_diff_cached_want = $embed_file('fixtures/git/diff_cached.expected.txt').to_string()
const bench_log_raw = $embed_file('fixtures/git/log.txt').to_string()
const bench_log_want = $embed_file('fixtures/git/log.expected.txt').to_string()
const bench_log_stat_raw = $embed_file('fixtures/git/log_stat.txt').to_string()
const bench_log_stat_want = $embed_file('fixtures/git/log_stat.expected.txt').to_string()
const bench_status_raw = $embed_file('fixtures/git/status.txt').to_string()
const bench_status_want = $embed_file('fixtures/git/status.expected.txt').to_string()

// BenchResult is one fixture's raw and compressed size.
pub struct BenchResult {
pub:
	name string
	raw  int
	out  int
}

// benchmark_results returns every golden fixture with its sizes.
pub fn benchmark_results() []BenchResult {
	return [
		BenchResult{'ls plain many', bench_ls_plain_raw.len, bench_ls_plain_want.len},
		BenchResult{'ls recursive', bench_ls_recursive_raw.len, bench_ls_recursive_want.len},
		BenchResult{'ls long', bench_ls_long_raw.len, bench_ls_long_want.len},
		BenchResult{'grep', bench_grep_raw.len, bench_grep_want.len},
		BenchResult{'rg', bench_rg_raw.len, bench_rg_want.len},
		BenchResult{'cat long', bench_cat_raw.len, bench_cat_want.len},
		BenchResult{'head long', bench_head_raw.len, bench_head_want.len},
		BenchResult{'tail long', bench_tail_raw.len, bench_tail_want.len},
		BenchResult{'git diff', bench_diff_raw.len, bench_diff_want.len},
		BenchResult{'git diff big', bench_diff_big_raw.len, bench_diff_big_want.len},
		BenchResult{'git diff cached', bench_diff_cached_raw.len, bench_diff_cached_want.len},
		BenchResult{'git log', bench_log_raw.len, bench_log_want.len},
		BenchResult{'git log stat', bench_log_stat_raw.len, bench_log_stat_want.len},
		BenchResult{'git status', bench_status_raw.len, bench_status_want.len},
	]
}

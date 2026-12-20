module filter

// Golden fixture pairs, embedded once here so the benchmark checks the same
// bytes the filter tests do.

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

// BenchCase is one golden pair under the benchmark rule.
struct BenchCase {
	name string
	raw  string
	want string
}

fn bench_cases() []BenchCase {
	return [
		BenchCase{'ls plain many', bench_ls_plain_raw, bench_ls_plain_want},
		BenchCase{'ls recursive', bench_ls_recursive_raw, bench_ls_recursive_want},
		BenchCase{'ls long', bench_ls_long_raw, bench_ls_long_want},
		BenchCase{'grep', bench_grep_raw, bench_grep_want},
		BenchCase{'rg', bench_rg_raw, bench_rg_want},
		BenchCase{'cat long', bench_cat_raw, bench_cat_want},
		BenchCase{'head long', bench_head_raw, bench_head_want},
		BenchCase{'tail long', bench_tail_raw, bench_tail_want},
		BenchCase{'git diff', bench_diff_raw, bench_diff_want},
		BenchCase{'git diff big', bench_diff_big_raw, bench_diff_big_want},
		BenchCase{'git diff cached', bench_diff_cached_raw, bench_diff_cached_want},
		BenchCase{'git log', bench_log_raw, bench_log_want},
		BenchCase{'git log stat', bench_log_stat_raw, bench_log_stat_want},
		BenchCase{'git status', bench_status_raw, bench_status_want},
	]
}

fn test_benchmark_never_grows() {
	for c in bench_cases() {
		assert c.want.len <= c.raw.len, '${c.name}: compressed output grew (${c.raw.len} -> ${c.want.len})'
	}
}

fn test_benchmark_saves_at_least_ten_percent() {
	for c in bench_cases() {
		if c.want == c.raw {
			continue
		}
		assert c.want.len * 100 <= c.raw.len * 90, '${c.name}: saved less than 10% (${c.raw.len} -> ${c.want.len})'
	}
}

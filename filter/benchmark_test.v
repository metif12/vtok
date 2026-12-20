module filter

fn test_benchmark_never_grows() {
	for c in benchmark_results() {
		assert c.out <= c.raw, '${c.name}: compressed output grew (${c.raw} -> ${c.out})'
	}
}

fn test_benchmark_saves_at_least_ten_percent() {
	for c in benchmark_results() {
		if c.out == c.raw {
			continue
		}
		assert c.out * 100 <= c.raw * 90, '${c.name}: saved less than 10% (${c.raw} -> ${c.out})'
	}
}

fn test_benchmark_has_a_corpus() {
	assert benchmark_results().len >= 10
}

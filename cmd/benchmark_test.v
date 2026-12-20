module cmd

fn test_benchmark_padding() {
	assert bench_pad_right('ab', 4) == 'ab  '
	assert bench_pad_right('abcdef', 4) == 'abcdef'
	assert bench_pad_left('ab', 4) == '  ab'
	assert bench_pad_left('abcdef', 4) == 'abcdef'
}

fn test_benchmark_cmd() {
	assert benchmark_cmd([])! == 0
	assert benchmark_cmd(['--json'])! == 0
	assert benchmark_cmd(['-h'])! == 0
	assert benchmark_cmd(['--nope'])! == 2
}

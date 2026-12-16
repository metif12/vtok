module filter

struct GoodFilter {}

fn (f GoodFilter) label() string {
	return 'good'
}

fn (f GoodFilter) matches(argv []string) bool {
	return argv.len > 0 && argv[0] == 'good'
}

fn (f GoodFilter) compress(_ string) !string {
	return 'ok'
}

struct ErrorFilter {}

fn (f ErrorFilter) label() string {
	return 'error'
}

fn (f ErrorFilter) matches(argv []string) bool {
	return argv.len > 0 && argv[0] == 'error'
}

fn (f ErrorFilter) compress(_ string) !string {
	return error('deliberate failure')
}

struct GrowFilter {}

fn (f GrowFilter) label() string {
	return 'grow'
}

fn (f GrowFilter) matches(argv []string) bool {
	return argv.len > 0 && argv[0] == 'grow'
}

fn (f GrowFilter) compress(raw string) !string {
	return raw + raw
}

struct EmptyFilter {}

fn (f EmptyFilter) label() string {
	return 'empty'
}

fn (f EmptyFilter) matches(argv []string) bool {
	return argv.len > 0 && argv[0] == 'empty'
}

fn (f EmptyFilter) compress(_ string) !string {
	return ''
}

fn test_good_filter_applies() {
	c := compress_with([GoodFilter{}], ['good'], 'a long raw output')
	assert c.applied
	assert c.text == 'ok'
	assert c.label == 'good'
}

fn test_failing_filter_falls_back_to_raw() {
	raw := 'raw output stays'
	c := compress_with([ErrorFilter{}], ['error'], raw)
	assert !c.applied
	assert c.text == raw
	assert c.label == 'passthrough'
}

fn test_filter_that_grows_is_rejected() {
	raw := 'short'
	c := compress_with([GrowFilter{}], ['grow'], raw)
	assert !c.applied
	assert c.text == raw
}

fn test_filter_that_erases_output_is_rejected() {
	raw := 'something was printed'
	c := compress_with([EmptyFilter{}], ['empty'], raw)
	assert !c.applied, 'a filter that returns nothing for non-empty input must not be applied'
	assert c.text == raw
}

fn test_empty_output_is_never_applied() {
	c := compress_with([EmptyFilter{}], ['empty'], '')
	assert !c.applied
	assert c.text == ''
}

fn test_no_matching_filter_is_passthrough() {
	raw := 'x'
	c := compress_with([GoodFilter{}], ['other'], raw)
	assert !c.applied
	assert c.text == raw
}

fn test_first_matching_filter_wins() {
	c := compress_with([ErrorFilter{}, GoodFilter{}], ['error'], 'raw')
	assert !c.applied, 'the first matching filter decides, even when it fails'
}

fn test_real_registry_never_grows_output() {
	raw := 'unrecognized output\nwith two lines'
	for argv in [['v', 'test'], ['git', 'status'], ['ls'], ['rm', '-rf', 'build']] {
		c := compress(argv, raw)
		assert c.text.len <= raw.len
	}
}

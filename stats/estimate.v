module stats

import os

// Estimator turns a byte count into an approximate token count. vtok never
// claims to be a tokenizer; the estimate is a rough, documented ratio.
pub interface Estimator {
	name() string
	estimate(bytes int) int
}

// BytesPerFour is the default: roughly four bytes per token.
pub struct BytesPerFour {}

// name returns the label shown in the dashboard.
pub fn (e BytesPerFour) name() string {
	return 'bytes/4'
}

// estimate returns bytes/4.
pub fn (e BytesPerFour) estimate(bytes int) int {
	return bytes / 4
}

// BytesPerThree suits code and CJK-heavy text better than prose.
pub struct BytesPerThree {}

// name returns the label shown in the dashboard.
pub fn (e BytesPerThree) name() string {
	return 'bytes/3'
}

// estimate returns bytes/3.
pub fn (e BytesPerThree) estimate(bytes int) int {
	return bytes / 3
}

// BytesPerTwo is the pessimistic choice for dense or non-English text.
pub struct BytesPerTwo {}

// name returns the label shown in the dashboard.
pub fn (e BytesPerTwo) name() string {
	return 'bytes/2'
}

// estimate returns bytes/2.
pub fn (e BytesPerTwo) estimate(bytes int) int {
	return bytes / 2
}

// estimator_from_name resolves a configured name, defaulting to bytes/4.
pub fn estimator_from_name(name string) Estimator {
	return match name.trim_space() {
		'bytes/3', 'bytes3' { BytesPerThree{} }
		'bytes/2', 'bytes2' { BytesPerTwo{} }
		else { BytesPerFour{} }
	}
}

// estimator_from_env reads VTOK_TOKEN_ESTIMATOR, defaulting to bytes/4.
pub fn estimator_from_env() Estimator {
	return estimator_from_name(os.getenv('VTOK_TOKEN_ESTIMATOR'))
}

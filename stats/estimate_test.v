module stats

import os

fn test_default_estimator() {
	e := estimator_from_name('')
	assert e.name() == 'bytes/4'
	assert e.estimate(30) == 7
	assert e.estimate(4) == 1
	assert e.estimate(0) == 0
}

fn test_named_estimators() {
	three := estimator_from_name('bytes/3')
	assert three.name() == 'bytes/3'
	assert three.estimate(30) == 10

	two := estimator_from_name('bytes2')
	assert two.name() == 'bytes/2'
	assert two.estimate(30) == 15

	assert estimator_from_name('nonsense').name() == 'bytes/4'
}

fn test_render_uses_the_given_estimator() {
	s := summarize([Record{
		cmd:    'ls'
		filter: 'ls'
		raw:    40
		out:    30
	}])
	text := render_summary_with(s, BytesPerTwo{})
	assert text.contains('(bytes/2)')
	assert text.contains('~15 kept')
}

fn test_estimator_from_env() {
	old := os.getenv('VTOK_TOKEN_ESTIMATOR')
	defer {
		if old == '' {
			os.unsetenv('VTOK_TOKEN_ESTIMATOR')
		} else {
			os.setenv('VTOK_TOKEN_ESTIMATOR', old, true)
		}
	}
	os.setenv('VTOK_TOKEN_ESTIMATOR', 'bytes/2', true)
	assert estimator_from_env().name() == 'bytes/2'
	os.unsetenv('VTOK_TOKEN_ESTIMATOR')
	assert estimator_from_env().name() == 'bytes/4'
}

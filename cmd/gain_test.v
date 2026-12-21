module cmd

import config
import os

fn test_token_estimator_precedence() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_gain_est_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	old_dir := os.getenv('VTOK_DATA_DIR')
	old_env := os.getenv('VTOK_TOKEN_ESTIMATOR')
	os.setenv('VTOK_DATA_DIR', dir, true)
	os.setenv('VTOK_TOKEN_ESTIMATOR', 'bytes/2', true)
	defer {
		if old_dir == '' {
			os.unsetenv('VTOK_DATA_DIR')
		} else {
			os.setenv('VTOK_DATA_DIR', old_dir, true)
		}
		if old_env == '' {
			os.unsetenv('VTOK_TOKEN_ESTIMATOR')
		} else {
			os.setenv('VTOK_TOKEN_ESTIMATOR', old_env, true)
		}
		os.rmdir_all(dir) or {}
	}
	// No explicit config value: the environment decides.
	assert token_estimator().name() == 'bytes/2'
	// An explicit config value wins over the environment.
	config.save(config.Config{
		token_estimator: 'bytes/3'
	}) or { panic(err) }
	assert token_estimator().name() == 'bytes/3'
}

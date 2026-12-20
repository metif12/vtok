module filter

fn test_cli_matches() {
	assert CliFilter{ kind: .test, name: 'tests' }.matches(['cargo', 'test'])
	assert CliFilter{ kind: .test, name: 'tests' }.matches(['npm', 'run', 'test'])
	assert CliFilter{ kind: .test, name: 'tests' }.matches(['pytest', '-q'])
	assert !CliFilter{ kind: .test, name: 'tests' }.matches(['cargo', 'build'])
	assert CliFilter{ kind: .build, name: 'build' }.matches(['tsc', '--noEmit'])
	assert CliFilter{ kind: .build, name: 'build' }.matches(['cmake', '--build', '.'])
	assert CliFilter{ kind: .lint, name: 'lint' }.matches(['cargo', 'clippy'])
	assert CliFilter{ kind: .lint, name: 'lint' }.matches(['eslint', '.'])
	assert !CliFilter{ kind: .lint, name: 'lint' }.matches(['ls'])
	assert CliFilter{ kind: .test, name: 'tests' }.matches(['make', 'test'])
	assert CliFilter{ kind: .test, name: 'tests' }.matches(['zig', 'build', 'test'])
	assert CliFilter{ kind: .test, name: 'tests' }.matches(['swift', 'test'])
	assert CliFilter{ kind: .build, name: 'build' }.matches(['make'])
	assert CliFilter{ kind: .build, name: 'build' }.matches(['ninja'])
	assert CliFilter{ kind: .build, name: 'build' }.matches(['zig', 'build'])
	assert CliFilter{ kind: .lint, name: 'lint' }.matches(['black', '--check', '.'])
	assert CliFilter{ kind: .install, name: 'install' }.matches(['poetry', 'install'])
	assert !CliFilter{ kind: .build, name: 'build' }.matches(['rm', '-rf'])
}

fn test_cli_short_output_is_left_alone() {
	raw := 'short output\n'
	assert CliFilter{ kind: .test, name: 'tests' }.compress(raw, ['cargo', 'test'])! == raw
}

fn test_cli_cargo_test_keeps_failures() {
	raw := [
		'   Compiling serde v1.0.0',
		'   Compiling tokio v1.0.0',
		'    Finished test profile in 1.2s',
		'     Running unittests src/lib.rs',
		'',
		'running 3 tests',
		'test math::adds ... ok',
		'test math::subtracts ... ok',
		'test math::fails ... FAILED',
		'',
		'failures:',
		'',
		'---- math::fails stdout ----',
		"thread 'math::fails' panicked at src/math.v:10:5:",
		'assertion failed: 1 + 1 == 3',
		'note: run with RUST_BACKTRACE=1 for a backtrace',
		'',
		'failures:',
		'    math::fails',
		'',
		'test result: FAILED. 2 passed; 1 failed; 0 ignored',
	].join('\n') + '\n'
	got := CliFilter{ kind: .test, name: 'tests' }.compress(raw, ['cargo', 'test'])!
	assert got.contains('test math::fails ... FAILED')
	assert got.contains('panicked')
	assert got.contains('assertion failed')
	assert got.contains('test result: FAILED')
	assert !got.contains('Compiling serde')
	assert !got.contains('math::adds ... ok')
	assert got.contains('vtok bypass cargo test')
	assert got.len < raw.len
}

fn test_cli_go_test_keeps_failures() {
	raw := [
		'=== RUN   TestAdd',
		'--- FAIL: TestAdd (0.00s)',
		'    add_test.go:10: got 3, want 4',
		'=== RUN   TestSub',
		'--- PASS: TestSub (0.00s)',
		'FAIL',
		'exit status 1',
		'FAIL\texample.com/m\t0.123s',
		'ok  \texample.com/other\t0.100s',
	].join('\n') + '\n'
	got := CliFilter{ kind: .test, name: 'tests' }.compress(raw, ['go', 'test', './...'])!
	assert got.contains('--- FAIL: TestAdd')
	assert got.contains('FAIL\texample.com/m')
	assert !got.contains('=== RUN')
	assert !got.contains('ok  \texample.com/other')
	assert got.len < raw.len
}

fn test_cli_pytest_keeps_the_summary() {
	mut raw := [
		'============================= test session starts ==============================',
		'collected 3 items',
		'',
		'tests/test_math.py ..F                                                   [100%]',
		'',
		'=================================== FAILURES ===================================',
		'_________________________________ test_add _____________________________________',
		'',
		'    def test_add():',
		'>       assert add(1, 1) == 3',
		'E       assert 2 == 3',
		'E        +  where 2 = add(1, 1)',
	].join('\n') + '\n'
	for i in 0 .. 30 {
		raw += '    frame_${i} (src/mod_${i}.py:10)\n'
	}
	raw += [
		'',
		'tests/test_math.py:3: AssertionError',
		'=========================== short test summary info ============================',
		'FAILED tests/test_math.py::test_add - assert 2 == 3',
		'========================= 1 failed, 2 passed in 0.12s =========================',
	].join('\n') + '\n'
	got := CliFilter{ kind: .test, name: 'tests' }.compress(raw, ['pytest'])!
	assert got.contains('FAILED tests/test_math.py::test_add')
	assert got.contains('1 failed, 2 passed')
	assert !got.contains('collected 3 items')
	assert got.len < raw.len
}

fn test_cli_build_keeps_errors_and_hides_progress() {
	mut raw := ''
	for i in 0 .. 40 {
		raw += '   Compiling crate_${i} v0.1.0\n'
	}
	raw += 'error[E0425]: cannot find value x in this scope\n'
	raw += '  --> src/main.v:10:5\n'
	raw += 'error: could not compile vtok due to 1 previous error\n'
	got := CliFilter{ kind: .build, name: 'build' }.compress(raw, ['cargo', 'build'])!
	assert got.contains('error[E0425]')
	assert got.contains('could not compile')
	assert !got.contains('Compiling crate_39')
	assert got.contains('vtok bypass cargo build')
	assert got.len < raw.len
}

fn test_cli_build_tsc_keeps_diagnostics() {
	mut raw := '> app@1.0.0 build\n> tsc\n\n'
	raw += 'src/a.ts(1,2): error TS2322: Type number is not assignable to type string.\n'
	raw += 'src/b.ts(3,4): warning TS6133: unused var.\n'
	for i in 0 .. 30 {
		raw += 'src/ok_${i}.ts(1,1): info TS0000: checking file.\n'
	}
	raw += 'Found 2 errors in 3 files.\n'
	got := CliFilter{ kind: .build, name: 'build' }.compress(raw, ['tsc'])!
	assert got.contains('error TS2322')
	assert got.contains('warning TS6133')
	assert got.contains('Found 2 errors')
	assert !got.contains('ok_15.ts')
	assert got.len < raw.len
}

fn test_cli_lint_keeps_problems() {
	mut raw := '/app/src/a.ts\n'
	for i in 0 .. 20 {
		raw += '  ${i}:2  error  no-unused-vars  member_${i}\n'
	}
	for i in 0 .. 20 {
		raw += '  ${i}:4  warning  prefer-const  value_${i}\n'
	}
	for i in 0 .. 30 {
		raw += '  src/clean_${i}.ts: no problems found in this file\n'
	}
	raw += '\n2 problems (1 error, 1 warning)\n'
	got := CliFilter{ kind: .lint, name: 'lint' }.compress(raw, ['eslint', '.'])!
	assert got.contains('no-unused-vars')
	assert got.contains('prefer-const')
	assert got.contains('problems')
	assert got.len < raw.len
}

fn test_cli_signal_cap() {
	mut raw := ''
	for i in 0 .. 200 {
		raw += 'error number ${i}\n'
	}
	got := CliFilter{ kind: .build, name: 'build' }.compress(raw, ['make', 'build'])!
	assert got.contains('error number 0')
	assert got.contains('error number 119')
	assert !got.contains('error number 120')
	assert got.contains('80 lines hidden')
}

fn test_cli_exit_aware_keeps_more_context_on_failure() {
	mut raw := 'Compiling one\n'
	for i in 0 .. 100 {
		raw += 'neutral ${i}\n'
	}
	f := CliFilter{ kind: .build, name: 'build' }
	ok := f.compress(raw, ['cargo', 'build'])!
	failed := f.compress_exit(raw, ['cargo', 'build'], 1)!
	assert failed.len > ok.len
	assert failed.contains('neutral 10')
	assert !ok.contains('neutral 10')
}

fn test_cli_registered() {
	mut labels := []string{}
	for f in all() {
		labels << f.label()
	}
	for want in ['tests', 'build', 'lint'] {
		assert want in labels
	}
}

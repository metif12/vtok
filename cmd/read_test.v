module cmd

import os

fn read_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_read_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	return dir
}

fn read_test_v_source() string {
	return [
		'module demo',
		'',
		'import os',
		'',
		'// Point is a coordinate.',
		'pub struct Point {',
		'pub:',
		'    x int',
		'    y int',
		'}',
		'',
		'// add sums two numbers.',
		'pub fn add(a int, b int) int {',
		'    mut total := a',
		'    total += b',
		'    if total > 0 {',
		'        println(total)',
		'    }',
		'    for i in 0 .. 10 {',
		'        total += i',
		'    }',
		'    println(total)',
		'    return total',
		'}',
		'',
		'pub fn empty() {',
		'}',
	].join('\n') + '\n'
}

fn test_read_summarizes_v_bodies_away() {
	dir := read_test_dir('v')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'demo.v')
	content := read_test_v_source()
	os.write_file(path, content) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert !got.error
	assert got.text.contains('pub fn add(a int, b int) int {')
	assert got.text.contains('// add sums two numbers.')
	assert got.text.contains('x int')
	assert !got.text.contains('println(total)'), got.text
	assert !got.text.contains('mut total')
	assert got.text.contains('10 body lines omitted')
	assert got.text.len < content.len
}

fn test_read_full_prints_every_byte() {
	dir := read_test_dir('full')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'demo.v')
	content := read_test_v_source()
	os.write_file(path, content) or { panic(err) }

	got := read_render(['--full', path])
	assert got.code == 0
	assert got.text == content
}

fn test_read_line_range() {
	dir := read_test_dir('range')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'demo.v')
	os.write_file(path, read_test_v_source()) or { panic(err) }

	got := read_render(['--lines', '1:2', path])
	assert got.code == 0
	assert got.text == 'module demo\n'
}

fn test_read_refuses_binary() {
	dir := read_test_dir('binary')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'blob.bin')
	os.write_file(path, 'abc\x00def') or { panic(err) }

	got := read_render([path])
	assert got.code == 1
	assert got.error
	assert got.text.contains('binary file')
}

fn test_read_errors() {
	missing := read_render(['vtok_read_no_such_file'])
	assert missing.code == 1
	assert missing.error

	unknown := read_render(['--nope'])
	assert unknown.code == 2
	assert unknown.error
	assert unknown.text.contains("unknown option '--nope'")

	no_file := read_render([])
	assert no_file.code == 2
	assert no_file.error

	help := read_render(['--help'])
	assert help.code == 0
	assert help.text.contains('usage: vtok read')
}

fn test_read_windows_long_plain_text() {
	dir := read_test_dir('window')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'notes.txt')
	mut body := ''
	for i in 0 .. 200 {
		body += 'line ${i}\n'
	}
	os.write_file(path, body) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text.contains('line 0')
	assert got.text.contains('line 199')
	assert !got.text.contains('line 150')
	assert got.text.contains('60 lines hidden')
	assert got.text.contains('vtok read ${path} --full')
}

fn test_read_summarizes_python_bodies_away() {
	dir := read_test_dir('python')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'demo.py')
	mut source := 'import os\n\nclass Greeter:\n    def __init__(self, name):\n'
	for i in 0 .. 20 {
		source += '        self.field_${i} = ${i}\n'
	}
	source += '\n    def greet(self):\n'
	for i in 0 .. 20 {
		source += '        print(self.field_${i})\n'
	}
	source += '        return self.name\n\ndef main():\n'
	for i in 0 .. 20 {
		source += '    g.step_${i}()\n'
	}
	source += '\nmain()\n'
	os.write_file(path, source) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text.contains('class Greeter:')
	assert got.text.contains('def greet(self):')
	assert got.text.contains('def main():')
	assert got.text.contains('main()')
	assert !got.text.contains('self.field_0 = 0')
	assert !got.text.contains('print(self.field_0)')
	assert got.text.contains('body lines omitted')
	assert got.text.len < source.len
}

fn test_read_summarizes_go_bodies_away() {
	dir := read_test_dir('go')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'demo.go')
	mut source := 'package demo\n\ntype Point struct {\n\tX int\n\tY int\n}\n\nfunc Add(a int, b int) int {\n'
	for i in 0 .. 20 {
		source += '\ttotal_${i} := ${i}\n'
	}
	source += '\treturn a + b\n}\n\nfunc (p Point) String() string {\n'
	for i in 0 .. 10 {
		source += '\tpart_${i} := ${i}\n'
	}
	source += '\treturn "point"\n}\n'
	os.write_file(path, source) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text.contains('type Point struct {')
	assert got.text.contains('X int')
	assert got.text.contains('func Add(a int, b int) int {')
	assert !got.text.contains('total_0 := 0')
	assert !got.text.contains('return "point"')
	assert got.text.contains('body lines omitted')
	assert got.text.len < source.len
}

fn test_read_summarizes_java_bodies_away() {
	dir := read_test_dir('java')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'Greeter.java')
	mut source := 'package demo;\n\npublic class Greeter {\n    private String name;\n\n    public Greeter(String name) {\n'
	for i in 0 .. 20 {
		source += '        this.name = name + "${i}";\n'
	}
	source += '    }\n\n    public String greet() {\n'
	for i in 0 .. 20 {
		source += '        System.out.println(this.name);\n'
	}
	source += '        return this.name;\n    }\n}\n'
	os.write_file(path, source) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text.contains('public class Greeter {')
	assert got.text.contains('private String name;')
	assert got.text.contains('public Greeter(String name) {')
	assert got.text.contains('public String greet() {')
	assert !got.text.contains('System.out.println')
	assert !got.text.contains('this.name = name')
	assert got.text.contains('body lines omitted')
	assert got.text.len < source.len
}

fn test_read_ignores_braces_in_strings() {
	dir := read_test_dir('brace_strings')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'a.v')
	source := [
		'fn a() {',
		"    println('{')",
		'}',
		'',
		'fn b() {',
		'    println("b")',
		'    println("more b")',
		'}',
	].join('\n') + '\n'
	os.write_file(path, source) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text.contains('fn b() {'), got.text
	assert !got.text.contains('unclosed function')
}

fn test_read_minifies_json() {
	dir := read_test_dir('json')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'data.json')
	os.write_file(path, '{\n  "a": [1, 2]\n}\n') or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text == '{"a":[1,2]}'
}

fn test_read_refuses_binary_late_in_the_file() {
	dir := read_test_dir('late_binary')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'blob.bin')
	os.write_file(path, 'x'.repeat(9000) + '\x00tail') or { panic(err) }

	got := read_render([path])
	assert got.code == 1
	assert got.error
	assert got.text.contains('binary file')
}

fn test_read_window_never_grows() {
	dir := read_test_dir('window_guard')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'blank.txt')
	content := '\n'.repeat(141)
	os.write_file(path, content) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text == content
}

fn test_read_invalid_json_falls_back_to_the_window() {
	dir := read_test_dir('bad_json')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'data.json')
	content := 'not json\n'
	os.write_file(path, content) or { panic(err) }

	got := read_render([path])
	assert got.code == 0
	assert got.text == content
}

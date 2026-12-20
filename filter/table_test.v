module filter

fn test_table_matches() {
	assert TableFilter{ name: 'docker' }.matches(['docker', 'ps'])
	assert TableFilter{ name: 'docker' }.matches(['docker', 'images'])
	assert TableFilter{ name: 'docker' }.matches(['docker', 'container', 'ls'])
	assert !TableFilter{ name: 'docker' }.matches(['docker', 'run', 'nginx'])
	assert TableFilter{ name: 'kubectl' }.matches(['kubectl', 'get', 'pods'])
	assert !TableFilter{ name: 'kubectl' }.matches(['kubectl', 'describe', 'pod', 'x'])
	assert TableFilter{ name: 'gh' }.matches(['gh', 'pr', 'list'])
	assert !TableFilter{ name: 'gh' }.matches(['gh', 'pr', 'view', '1'])
	assert TableFilter{ name: 'ps' }.matches(['ps'])
}

fn test_table_short_output_is_left_alone() {
	raw := 'NAME  STATUS\nweb   Running\ndb    Running\n'
	assert TableFilter{ name: 'kubectl' }.compress(raw, ['kubectl', 'get', 'pods'])! == raw
}

fn test_table_caps_rows_and_keeps_errors() {
	mut raw := 'NAME   READY   STATUS\n'
	for i in 0 .. 30 {
		raw += 'pod_${i}   1/1     Running\n'
	}
	raw += 'Error from server: connection refused\n'
	got := TableFilter{ name: 'kubectl' }.compress(raw, ['kubectl', 'get', 'pods'])!
	assert got.starts_with('NAME   READY   STATUS')
	assert got.contains('pod_0 ')
	assert got.contains('pod_14 ')
	assert !got.contains('pod_15 ')
	assert got.contains('15 rows hidden')
	assert got.contains('Error from server')
	assert got.contains('vtok bypass kubectl get pods')
}

fn test_table_cuts_long_rows() {
	mut raw := 'ID  NAME\n'
	for i in 0 .. 20 {
		raw += '${i}  ' + 'x'.repeat(500) + '\n'
	}
	got := TableFilter{ name: 'docker' }.compress(raw, ['docker', 'ps'])!
	// The row is `N  ` plus x's, cut at 300 bytes.
	assert got.contains('x'.repeat(297) + '...')
	assert !got.contains('x'.repeat(298))
}

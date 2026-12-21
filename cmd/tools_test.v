module cmd

fn test_tools_cmd() {
	assert tools_cmd([])! == 0
	assert tools_cmd(['-h'])! == 0
	assert tools_cmd(['--bogus'])! == 2
}

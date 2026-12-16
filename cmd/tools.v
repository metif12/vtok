module cmd

import vtools

// tools_cmd lists the commands vtok can run even when the real executable is
// not installed.
pub fn tools_cmd(_ []string) !int {
	println(vtools.tool_names().join(' '))
	return 0
}

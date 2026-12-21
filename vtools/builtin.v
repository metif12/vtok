module vtools

// ToolResult is the merged output of one builtin tool and its exit code.
pub struct ToolResult {
pub:
	output    string
	exit_code int
}

// ToolFn is the entry point of one builtin tool, called with argv[1..].
pub type ToolFn = fn (args []string) ToolResult

// tools maps a command name to its builtin implementation.
pub fn tools() map[string]ToolFn {
	return {
		'cat':  cat
		'dir':  ls
		'find': find
		'grep': grep
		'head': head
		'ls':   ls
		'sort': sort_tool
		'tail': tail
		'tree': tree
		'wc':   wc
	}
}

// find_tool returns the builtin implementation of name, if there is one.
pub fn find_tool(name string) ?ToolFn {
	all := tools()
	if name in all {
		return all[name]
	}
	return none
}

// tool_names returns every builtin tool name, sorted, for error messages.
pub fn tool_names() []string {
	mut names := tools().keys()
	names.sort()
	return names
}

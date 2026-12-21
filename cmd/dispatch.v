module cmd

// dispatch routes the command line and returns the process exit code.
pub fn dispatch(args []string) !int {
	if args.len == 0 {
		help()
		return 0
	}
	match args[0] {
		'gain' { return gain(args[1..])! }
		'init' { return init_hook(args[1..])! }
		'rewrite' { return rewrite(args[1..])! }
		'hook' { return hook(args[1..])! }
		'version', '--version' { return version(args[1..])! }
		'tools' { return tools_cmd(args[1..])! }
		'--builtin' { return tool_cmd(args[1..])! }
		'recall' { return recall(args[1..])! }
		'read' { return read_cmd(args[1..])! }
		'mcp' { return mcp_cmd(args[1..])! }
		'session' { return session(args[1..])! }
		'discover' { return discover_cmd(args[1..])! }
		'config' { return config_cmd(args[1..])! }
		'completion' { return completion_cmd(args[1..])! }
		'benchmark' { return benchmark_cmd(args[1..])! }
		'proxy' { return proxy_cmd(args[1..])! }
		'--json' { return run_command_with(args[1..], RunOptions{ json: true })! }
		'bypass' { return run_command(args[1..], true)! }
		'help', '--help', '-h' {
			help()
			return 0
		}
		else { return run_command(args, false)! }
	}
}

module cmd

// completion_words is every first argument the CLI understands.
const completion_words = ['gain', 'init', 'rewrite', 'hook', 'version', 'tools', 'bypass', 'recall',
	'read', 'mcp', 'session', 'discover', 'config', 'completion', 'benchmark', 'proxy', 'help']

// completion_cmd prints a completion script for one shell.
pub fn completion_cmd(args []string) !int {
	if args.len == 1 && (args[0] == '-h' || args[0] == '--help') {
		println('usage: vtok completion <bash|zsh|fish|powershell>')
		return 0
	}
	if args.len == 0 {
		eprintln('usage: vtok completion <bash|zsh|fish|powershell>')
		return 2
	}
	script := completion_script(args[0]) or {
		eprintln("vtok completion: unknown shell '${args[0]}'")
		return 2
	}
	print(script)
	return 0
}

// completion_script returns the script for shell, or none when unsupported.
fn completion_script(shell string) ?string {
	words := completion_words.join(' ')
	match shell {
		'bash' {
			return '_vtok() {\n' +
				'    local cur\n' +
				'    cur="$' + '{COMP_WORDS[COMP_CWORD]}"\n' +
				'    if [ "$COMP_CWORD" -eq 1 ]; then\n' +
				'        COMPREPLY=( $(compgen -W "${words}" -- "$cur") )\n' +
				'    fi\n' +
				'}\n' +
				'complete -F _vtok vtok\n'
		}
		'zsh' {
			return '#compdef vtok\n' +
				'_vtok() {\n' +
				'    local -a commands\n' +
				'    commands=(${words})\n' +
				'    _describe command commands\n' +
				'}\n' +
				'_vtok "$@"\n'
		}
		'fish' {
			mut script := 'complete -c vtok -f\n'
			for word in completion_words {
				script += "complete -c vtok -n '__fish_use_subcommand' -a ${word}\n"
			}
			return script
		}
		'powershell', 'pwsh' {
			mut quoted := []string{}
			for word in completion_words {
				quoted << "'${word}'"
			}
			return 'Register-ArgumentCompleter -Native -CommandName vtok -ScriptBlock {\n' +
				'    param($wordToComplete)\n' +
				'    @(' + quoted.join(', ') + ') |\n' +
				'        Where-Object { $_ -like "$wordToComplete*" } |\n' +
				'        ForEach-Object { [System.Management.Automation.CompletionResult]::new($_, $_, "ParameterValue", $_) }\n' +
				'}\n'
		}
		else {
			return none
		}
	}
}

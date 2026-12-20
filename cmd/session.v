module cmd

import json2
import stats

// session shows which filters actually applied across the recorded runs.
pub fn session(args []string) !int {
	mut as_json := false
	for arg in args {
		match arg {
			'--json' {
				as_json = true
			}
			'-h', '--help' {
				session_help()
				return 0
			}
			else {
				eprintln("vtok session: unknown option '${arg}'")
				return 2
			}
		}
	}
	summary := stats.session_summary(stats.load())
	if as_json {
		println(json2.encode(summary))
	} else {
		println(stats.render_session(summary))
	}
	return 0
}

fn session_help() {
	println('usage: vtok session [--json]')
	println('')
	println('Shows how often each filter applied across the recorded runs.')
}

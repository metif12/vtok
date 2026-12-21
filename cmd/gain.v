module cmd

import config
import stats

enum GainMode {
	summary
	graph
	daily
	json
	history
}

// max_history is the largest --history count accepted.
const max_history = 200

// token_estimator resolves the estimator: an explicit config value wins,
// otherwise VTOK_TOKEN_ESTIMATOR decides, so every entry point agrees.
fn token_estimator() stats.Estimator {
	cfg := config.load()
	if cfg.token_estimator != config.default_token_estimator {
		return stats.estimator_from_name(cfg.token_estimator)
	}
	return stats.estimator_from_env()
}

// gain prints the savings dashboard.
pub fn gain(args []string) !int {
	mut mode := GainMode.summary
	mut history_count := stats.history_limit
	mut i := 0
	for i < args.len {
		arg := args[i]
		match arg {
			'--graph' { mode = .graph }
			'--daily' { mode = .daily }
			'--json' { mode = .json }
			'--history' {
				mode = .history
				if i + 1 < args.len && !args[i + 1].starts_with('-') {
					n := args[i + 1].int()
					if n <= 0 {
						eprintln("vtok gain: invalid history count '${args[i + 1]}'")
						gain_usage()
						return 2
					}
					history_count = if n > max_history { max_history } else { n }
					i++
				}
			}
			'-h', '--help' {
				gain_help()
				return 0
			}
			else {
				eprintln("vtok gain: unknown option '${arg}'")
				gain_usage()
				return 2
			}
		}
		i++
	}
	records := stats.load()
	est := token_estimator()
	match mode {
		.summary { println(stats.render_summary_with(stats.summarize(records), est)) }
		.graph { println(stats.render_graph(records)) }
		.daily { println(stats.render_daily(records)) }
		.json { println(stats.render_json_with(stats.summarize(records), est)) }
		.history { println(stats.render_history(records, history_count)) }
	}
	return 0
}

fn gain_usage() {
	eprintln('usage: vtok gain [--graph|--daily|--json|--history [N]]')
}

fn gain_help() {
	println('usage: vtok gain [options]')
	println('')
	println('options:')
	println('  --graph        ASCII bars of saved bytes per day (last 30 days)')
	println('  --daily        day-by-day table of commands, raw, kept and saved bytes')
	println('  --json         machine-readable summary')
	println('  --history [N]  last N records (default ${stats.history_limit}, max ${max_history}), newest first')
	println('  -h, --help     show this help')
	println('')
	println('with no option, vtok gain prints the overall summary')
}

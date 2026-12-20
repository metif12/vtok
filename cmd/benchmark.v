module cmd

import filter
import json2

// bench_pad_right pads s with spaces to width.
fn bench_pad_right(s string, width int) string {
	if s.len >= width {
		return s
	}
	return s + ' '.repeat(width - s.len)
}

// bench_pad_left pads s on the left to width.
fn bench_pad_left(s string, width int) string {
	if s.len >= width {
		return s
	}
	return ' '.repeat(width - s.len) + s
}

// benchmark_cmd prints per-case compression ratios from the golden corpus.
pub fn benchmark_cmd(args []string) !int {
	mut as_json := false
	for arg in args {
		match arg {
			'--json' {
				as_json = true
			}
			'-h', '--help' {
				benchmark_help()
				return 0
			}
			else {
				eprintln("vtok benchmark: unknown option '${arg}'")
				return 2
			}
		}
	}
	results := filter.benchmark_results()
	if as_json {
		println(json2.encode(results))
		return 0
	}
	mut lines := []string{}
	mut raw_total := 0
	mut out_total := 0
	lines << '${bench_pad_right('CASE', 20)} ${bench_pad_left('RAW', 8)} ${bench_pad_left('OUT', 8)} ${bench_pad_left('SAVED', 8)}  RATIO'
	for r in results {
		raw_total += r.raw
		out_total += r.out
		pct := if r.raw == 0 { 0.0 } else { f64(r.raw - r.out) * 100.0 / f64(r.raw) }
		lines << '${bench_pad_right(r.name, 20)} ${bench_pad_left('${r.raw}', 8)} ${bench_pad_left('${r.out}', 8)} ${bench_pad_left('${r.raw - r.out}', 8)}  ${pct:5.1f}%'
	}
	pct := if raw_total == 0 { 0.0 } else { f64(raw_total - out_total) * 100.0 / f64(raw_total) }
	lines << '${bench_pad_right('total', 20)} ${bench_pad_left('${raw_total}', 8)} ${bench_pad_left('${out_total}', 8)} ${bench_pad_left('${raw_total - out_total}', 8)}  ${pct:5.1f}%'
	println(lines.join('\n'))
	return 0
}

fn benchmark_help() {
	println('usage: vtok benchmark [--json]')
	println('')
	println('Runs the golden fixture corpus through the size rules and prints')
	println('the per-case compression ratio.')
}

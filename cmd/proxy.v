module cmd

import cache
import net.http
import proxy
import stats
import time

// ProxyOptions configures the forwarding proxy.
struct ProxyOptions {
mut:
	port             int
	upstream         string
	compress_history int
}

// ProxyHandler forwards every request to the upstream, optionally compressing
// the older tool results of a conversation first.
struct ProxyHandler {
	opts ProxyOptions
}

// proxy_cmd runs `vtok proxy`: forward to the upstream, keep recent history.
pub fn proxy_cmd(args []string) !int {
	mut opts := ProxyOptions{
		port: 8899
	}
	mut i := 0
	for i < args.len {
		arg := args[i]
		match arg {
			'--port', '--upstream', '--compress-history' {
				if i + 1 >= args.len {
					eprintln('vtok proxy: ${arg} needs a value')
					return 2
				}
				i++
				value := args[i]
				match arg {
					'--port' {
						opts.port = discover_count(value) or {
							eprintln("vtok proxy: invalid port '${value}'")
							return 2
						}
						if opts.port <= 0 || opts.port > 65535 {
							eprintln("vtok proxy: invalid port '${value}'")
							return 2
						}
					}
					'--upstream' {
						opts.upstream = value.trim_right('/')
					}
					else {
						opts.compress_history = discover_count(value) or {
							eprintln("vtok proxy: invalid count '${value}'")
							return 2
						}
					}
				}
			}
			'-h', '--help' {
				proxy_help()
				return 0
			}
			else {
				eprintln("vtok proxy: unknown option '${arg}'")
				return 2
			}
		}
		i++
	}
	if opts.upstream == '' {
		eprintln('vtok proxy: --upstream URL is required')
		return 2
	}
	mut server := &http.Server{
		addr:    '127.0.0.1:${opts.port}'
		handler: ProxyHandler{
			opts: opts
		}
	}
	eprintln('vtok proxy: http://127.0.0.1:${opts.port} -> ${opts.upstream}')
	server.listen_and_serve()
	return 0
}

// proxy_forward_headers are the request headers passed to the upstream: the
// credentials and the protocol hints, never the proxy's own host.
const proxy_forward_headers = ['Authorization', 'Content-Type', 'X-Api-Key', 'Anthropic-Version',
	'Anthropic-Beta', 'OpenAI-Beta', 'OpenAI-Organization']

// handle forwards one request and records what it did.
pub fn (h ProxyHandler) handle(req http.Request) http.Response {
	mut body := req.data
	mut compressed := 0
	if h.opts.compress_history > 0 {
		if shape := proxy.shape_for_path(req.url) {
			if plan := proxy.plan(body, shape, h.opts.compress_history) {
				mut ids := []string{}
				for content in plan.contents {
					ids << (cache.store(content, 'proxy tool result') or { '' })
				}
				if ids.len == plan.contents.len && '' !in ids {
					body = proxy.apply(plan, ids)
					compressed = ids.len
				}
			}
		}
	}
	mut out_req := http.Request{
		method: req.method
		url:    h.opts.upstream + req.url
		data:   body
	}
	for name in proxy_forward_headers {
		if value := req.header.get_custom(name) {
			out_req.header.add_custom(name, value) or {}
		}
	}
	resp := out_req.do() or {
		code := if err.code() >= 400 && err.code() < 600 { err.code() } else { 502 }
		return proxy_text_response(code, err.msg())
	}
	stats.record(stats.Record{
		ts:     time.now().unix()
		cmd:    'proxy ${req.method} ${req.url}'
		filter: if compressed > 0 { 'proxy-compressed' } else { 'proxy' }
		raw:    req.data.len
		out:    body.len
		exit:   resp.status_code
		cwd:    ''
	}) or {}
	mut header := http.Header{}
	if ct := resp.header.get(.content_type) {
		header.add(.content_type, ct)
	}
	return http.new_response(http.ResponseConfig{
		status: resp.status()
		header: header
		body:   resp.body
	})
}

// proxy_text_response builds a plain-text answer with an explicit status.
fn proxy_text_response(status int, message string) http.Response {
	mut header := http.Header{}
	header.add(.content_type, 'text/plain; charset=utf-8')
	mut resp := http.new_response(http.ResponseConfig{
		header: header
		body:   message
	})
	// set_status fills the reason phrase too; a bare status_code would send
	// "502 OK".
	resp.set_status(http.status_from_int(status))
	return resp
}

fn proxy_help() {
	println('usage: vtok proxy --upstream URL [--port PORT] [--compress-history N]')
	println('')
	println('Forwards API requests to the upstream and, with --compress-history,')
	println('replaces tool results older than the last N messages with a')
	println('vtok recall pointer. Off by default: rewriting can cost the')
	println("upstream's prompt cache, so turn it on deliberately.")
}

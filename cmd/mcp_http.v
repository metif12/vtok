module cmd

import net.http
import os

// mcp_http_path is the single MCP endpoint served over HTTP.
const mcp_http_path = '/mcp'

// McpHttpHandler serves the JSON-RPC handler over the Streamable HTTP
// transport: POST with JSON responses, no SSE stream and no sessions.
// A non-empty token requires an `Authorization: Bearer <token>` header.
pub struct McpHttpHandler {
pub:
	token string
}

// handle answers one HTTP request.
pub fn (h McpHttpHandler) handle(req http.Request) http.Response {
	if h.token == '' {
		return mcp_http_response(req)
	}
	return mcp_http_response_with(req, h.token)
}

// mcp_http_response is the testable core without a token.
fn mcp_http_response(req http.Request) http.Response {
	return mcp_http_response_with(req, '')
}

// mcp_http_response_with is the testable core: status, content type and body
// for one request, with the optional bearer token enforced.
fn mcp_http_response_with(req http.Request, token string) http.Response {
	if req.url.all_before('?') != mcp_http_path {
		return mcp_http_error(.not_found, 'not found')
	}
	match req.method {
		.post {}
		.get {
			return mcp_http_error(.method_not_allowed, 'SSE streams are not offered')
		}
		.delete {
			return mcp_http_error(.method_not_allowed, 'sessions are not used')
		}
		else {
			return mcp_http_error(.method_not_allowed, 'method not allowed')
		}
	}
	if !mcp_http_origin_ok(req.header.get(.origin) or { '' }) {
		return mcp_http_error(.forbidden, 'origin not allowed')
	}
	if token != '' {
		auth := req.header.get_custom('Authorization') or { '' }
		if auth != 'Bearer ' + token {
			return mcp_http_error(.unauthorized, 'missing or wrong bearer token')
		}
	}
	protocol := req.header.get_custom('MCP-Protocol-Version') or { '' }
	if !mcp_protocol_ok(protocol) {
		return mcp_http_error(.bad_request, 'unsupported MCP-Protocol-Version')
	}
	ctype := (req.header.get(.content_type) or { '' }).all_before(';').trim_space().to_lower()
	if ctype != 'application/json' {
		return mcp_http_error(.unsupported_media_type, 'content type must be application/json')
	}
	body := req.data.trim_space()
	if body == '' || body.starts_with('[') || !body.starts_with('{') {
		return mcp_http_error(.bad_request, 'body must be one JSON-RPC object')
	}
	answer := mcp_handle(body)
	if answer == '' {
		// A notification or a response has no JSON-RPC answer.
		mut accepted := http.Response{}
		accepted.set_status(.accepted)
		return accepted
	}
	mut header := http.Header{}
	header.add(.content_type, 'application/json')
	return http.new_response(http.ResponseConfig{
		status: .ok
		header: header
		body:   answer
	})
}

// mcp_http_error builds a plain-text HTTP error.
fn mcp_http_error(status http.Status, message string) http.Response {
	mut header := http.Header{}
	header.add(.content_type, 'text/plain; charset=utf-8')
	return http.new_response(http.ResponseConfig{
		status: status
		header: header
		body:   message + '\n'
	})
}

// mcp_http_origin_ok accepts no Origin (non-browser clients) and localhost
// origins only, per the DNS rebinding rule in the transport spec.
fn mcp_http_origin_ok(origin string) bool {
	if origin == '' {
		return true
	}
	rest := origin.all_after('://').to_lower()
	authority := rest.all_before('/')
	host := if authority.starts_with('[') {
		authority.all_before(']') + ']'
	} else {
		authority.all_before(':')
	}
	return host == '127.0.0.1' || host == 'localhost' || host == '[::1]'
}

// mcp_protocol_ok accepts an absent version or a YYYY-MM-DD one. The server
// does not branch on the revision, so any well-formed date is supported.
fn mcp_protocol_ok(value string) bool {
	if value == '' {
		return true
	}
	parts := value.split('-')
	if parts.len != 3 || parts[0].len != 4 || parts[1].len != 2 || parts[2].len != 2 {
		return false
	}
	for part in parts {
		for ch in part.bytes() {
			if ch < `0` || ch > `9` {
				return false
			}
		}
	}
	return true
}

// mcp_http_cmd serves the MCP endpoint until the process is stopped.
pub fn mcp_http_cmd(args []string) !int {
	mut addr := '127.0.0.1:8080'
	mut token := os.getenv('VTOK_MCP_TOKEN')
	mut i := 0
	for i < args.len {
		arg := args[i]
		if arg == '--token' {
			if i + 1 >= args.len {
				eprintln('vtok mcp: --token needs a value')
				return 2
			}
			i++
			token = args[i]
			i++
			continue
		}
		if arg.starts_with('-') {
			eprintln("vtok mcp: unknown option '${arg}'")
			return 2
		}
		addr = arg
		i++
	}
	mut server := &http.Server{
		addr:    addr
		handler: McpHttpHandler{
			token: token
		}
	}
	eprintln('vtok mcp: listening on http://${addr}${mcp_http_path}')
	server.listen_and_serve()
	return 0
}

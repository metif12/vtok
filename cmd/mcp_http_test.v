module cmd

import net.http

fn mcp_http_req(method http.Method, url string, body string, content_type string, origin string, protocol string) http.Request {
	mut header := http.Header{}
	if content_type != '' {
		header.add(.content_type, content_type)
	}
	if origin != '' {
		header.add(.origin, origin)
	}
	if protocol != '' {
		header.add_custom('MCP-Protocol-Version', protocol) or { panic(err) }
	}
	return http.Request{
		method: method
		url:    url
		header: header
		data:   body
	}
}

fn test_mcp_http_initialize() {
	body := '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
	resp := mcp_http_response(mcp_http_req(.post, '/mcp', body, 'application/json', '', ''))
	assert resp.status() == .ok
	assert (resp.header.get(.content_type) or { '' }).contains('application/json')
	assert resp.body.contains('"protocolVersion"')
}

fn test_mcp_http_notification_is_accepted() {
	resp := mcp_http_response(mcp_http_req(.post, '/mcp',
		'{"jsonrpc":"2.0","method":"notifications/initialized"}', 'application/json', '', ''))
	assert resp.status() == .accepted
	assert resp.body == ''
}

fn test_mcp_http_rejects() {
	ping := '{"jsonrpc":"2.0","id":1,"method":"ping"}'
	assert mcp_http_response(mcp_http_req(.post, '/other', ping, 'application/json', '',
		'')).status() == .not_found
	assert mcp_http_response(mcp_http_req(.get, '/mcp', '', '', '', '')).status() == .method_not_allowed
	assert mcp_http_response(mcp_http_req(.delete, '/mcp', '', '', '', '')).status() == .method_not_allowed
	assert mcp_http_response(mcp_http_req(.post, '/mcp', ping, 'application/json',
		'https://evil.example', '')).status() == .forbidden
	assert mcp_http_response(mcp_http_req(.post, '/mcp', ping, 'text/plain', '',
		'')).status() == .unsupported_media_type
	assert mcp_http_response(mcp_http_req(.post, '/mcp', ping, 'application/json', '', 'nope')).status() == .bad_request
	assert mcp_http_response(mcp_http_req(.post, '/mcp', '[${ping}]', 'application/json', '',
		'')).status() == .bad_request
}

fn test_mcp_http_bearer_token() {
	body := '{"jsonrpc":"2.0","id":1,"method":"ping"}'
	open := mcp_http_response_with(mcp_http_req(.post, '/mcp', body, 'application/json', '', ''),
		'')
	assert open.status() == .ok

	locked := mcp_http_response_with(mcp_http_req(.post, '/mcp', body, 'application/json', '',
		''), 'secret')
	assert locked.status() == .unauthorized

	mut header := http.Header{}
	header.add(.content_type, 'application/json')
	header.add_custom('Authorization', 'Bearer secret') or { panic(err) }
	authed := mcp_http_response_with(http.Request{
		method: .post
		url:    '/mcp'
		header: header
		data:   body
	}, 'secret')
	assert authed.status() == .ok
}

fn test_mcp_http_origin_and_protocol_helpers() {
	assert mcp_http_origin_ok('')
	assert mcp_http_origin_ok('http://localhost:3000')
	assert mcp_http_origin_ok('http://127.0.0.1:8080')
	assert mcp_http_origin_ok('http://[::1]:8080')
	assert !mcp_http_origin_ok('https://evil.example')
	assert !mcp_http_origin_ok('http://localhost.evil.com')
	assert !mcp_http_origin_ok('http://127.0.0.1.evil.com')
	assert mcp_protocol_ok('')
	assert mcp_protocol_ok('2025-06-18')
	assert !mcp_protocol_ok('latest')
	assert !mcp_protocol_ok('2025-6-18')
}

module cmd

fn test_proxy_text_response_status() {
	resp := proxy_text_response(502, 'boom')
	assert resp.status() == .bad_gateway
	assert resp.status_msg == 'Bad Gateway'
	assert resp.body == 'boom'
	not_found := proxy_text_response(404, 'gone')
	assert not_found.status() == .not_found
	assert not_found.status_msg == 'Not Found'
}

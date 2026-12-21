module cmd

import cache
import io
import json2
import os
import stats

// mcp_protocol_version is the MCP revision this server implements: the
// JSON-RPC over stdio and Streamable HTTP basics with tools, resources and
// prompts, as defined by the 2024-11-05 revision.
pub const mcp_protocol_version = '2024-11-05'

// McpServerInfo identifies this server in the initialize answer.
struct McpServerInfo {
	name    string
	version string
}

// McpInitResult is the initialize result.
struct McpInitResult {
	protocol_version string @[json: 'protocolVersion']
	capabilities     map[string]json2.Any
	server_info      McpServerInfo @[json: 'serverInfo']
}

// McpInitResponse answers initialize.
struct McpInitResponse {
	jsonrpc string
	id      json2.Any
	result  McpInitResult
}

// McpTool describes one tool for tools/list.
struct McpTool {
	name         string
	description  string
	input_schema map[string]json2.Any @[json: 'inputSchema']
}

// McpListResult is the tools/list result.
struct McpListResult {
	tools []McpTool
}

// McpListResponse answers tools/list.
struct McpListResponse {
	jsonrpc string
	id      json2.Any
	result  McpListResult
}

// McpContent is one text block in a tool result.
struct McpContent {
	typ  string @[json: 'type']
	text string
}

// McpCallResult is the tools/call result.
struct McpCallResult {
	content  []McpContent
	is_error bool @[json: 'isError']
}

// McpCallResponse answers tools/call.
struct McpCallResponse {
	jsonrpc string
	id      json2.Any
	result  McpCallResult
}

// McpRpcError is one JSON-RPC error object.
struct McpRpcError {
	code    int
	message string
}

// McpErrorResponse answers a request that could not be served.
struct McpErrorResponse {
	jsonrpc string
	id      json2.Any
	error   McpRpcError
}

// McpMapResponse carries a plain object result, such as ping's empty one.
struct McpMapResponse {
	jsonrpc string
	id      json2.Any
	result  map[string]json2.Any
}

// McpResource describes one cached output as an MCP resource.
struct McpResource {
	uri         string
	name        string
	description string
	mime_type   string @[json: 'mimeType']
}

// McpResourceListResult is the resources/list result.
struct McpResourceListResult {
	resources []McpResource
}

// McpResourceListResponse answers resources/list.
struct McpResourceListResponse {
	jsonrpc string
	id      json2.Any
	result  McpResourceListResult
}

// McpResourceContent is one resource body.
struct McpResourceContent {
	uri       string
	mime_type string @[json: 'mimeType']
	text      string
}

// McpResourceReadResult is the resources/read result.
struct McpResourceReadResult {
	contents []McpResourceContent
}

// McpResourceReadResponse answers resources/read.
struct McpResourceReadResponse {
	jsonrpc string
	id      json2.Any
	result  McpResourceReadResult
}

// McpPromptArgument describes one prompt argument.
struct McpPromptArgument {
	name        string
	description string
	required    bool
}

// McpPrompt describes one reusable prompt.
struct McpPrompt {
	name        string
	description string
	arguments   []McpPromptArgument
}

// McpPromptListResult is the prompts/list result.
struct McpPromptListResult {
	prompts []McpPrompt
}

// McpPromptListResponse answers prompts/list.
struct McpPromptListResponse {
	jsonrpc string
	id      json2.Any
	result  McpPromptListResult
}

// McpPromptMessageContent is the text of one prompt message.
struct McpPromptMessageContent {
	typ  string @[json: 'type']
	text string
}

// McpPromptMessage is one message a prompt expands to.
struct McpPromptMessage {
	role    string
	content McpPromptMessageContent
}

// McpPromptGetResult is the prompts/get result.
struct McpPromptGetResult {
	description string
	messages    []McpPromptMessage
}

// McpPromptGetResponse answers prompts/get.
struct McpPromptGetResponse {
	jsonrpc string
	id      json2.Any
	result  McpPromptGetResult
}

// mcp_cmd serves MCP over stdio by default, or over HTTP with --http.
pub fn mcp_cmd(args []string) !int {
	if args.len > 0 && args[0] == '--http' {
		return mcp_http_cmd(args[1..])!
	}
	if args.len > 0 && (args[0] == '-h' || args[0] == '--help') {
		mcp_help()
		return 0
	}
	if args.len > 0 {
		eprintln("vtok mcp: unknown option '${args[0]}'")
		return 2
	}
	mut reader := io.new_buffered_reader(reader: os.stdin())
	for {
		line := reader.read_line() or { break }
		if line.trim_space() == '' {
			continue
		}
		response := mcp_handle(line)
		if response != '' {
			println(response)
		}
	}
	return 0
}

fn mcp_help() {
	println('usage: vtok mcp [--http [ADDR] [--token TOKEN]]')
	println('')
	println('Serves MCP over stdio by default, or over Streamable HTTP')
	println('(POST /mcp, JSON responses) on 127.0.0.1:8080 with --http.')
	println('--token (or VTOK_MCP_TOKEN) requires Authorization: Bearer TOKEN.')
}

// mcp_handle answers one request line. Notifications get '' because the
// protocol forbids a response to them.
pub fn mcp_handle(line string) string {
	root := json2.decode[json2.Any](line) or {
		return mcp_error_line(json2.Any(json2.null), -32700, 'Parse error')
	}
	req := root.as_map()
	id := req['id'] or { json2.Any(json2.null) }
	// A response (result or error, no method) is never answered, and a
	// notification (no id) must not be answered either: JSON-RPC 2.0 forbids
	// replies to both, and the HTTP transport turns that into 202 Accepted.
	if 'method' !in req && ('result' in req || 'error' in req) {
		return ''
	}
	method := (req['method'] or { json2.Any('') }).str()
	if method == '' {
		return mcp_error_line(id, -32600, 'Invalid Request')
	}
	if 'id' !in req {
		return ''
	}
	params := (req['params'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	match method {
		'initialize' {
			return mcp_initialize(id, params)
		}
		'ping' {
			return json2.encode(McpMapResponse{
				jsonrpc: '2.0'
				id:      id
				result:  map[string]json2.Any{}
			})
		}
		'tools/list' {
			return json2.encode(McpListResponse{
				jsonrpc: '2.0'
				id:      id
				result:  McpListResult{
					tools: mcp_tools()
				}
			})
		}
		'tools/call' {
			return json2.encode(McpCallResponse{
				jsonrpc: '2.0'
				id:      id
				result:  mcp_tools_call(params)
			})
		}
		'resources/list' {
			return mcp_resources_list(id)
		}
		'resources/read' {
			return mcp_resources_read(id, params)
		}
		'prompts/list' {
			return mcp_prompts_list(id)
		}
		'prompts/get' {
			return mcp_prompts_get(id, params)
		}
		else {
			return mcp_error_line(id, -32601, 'Method not found: ${method}')
		}
	}
}

// mcp_resource_uri returns the URI for one cached id.
fn mcp_resource_uri(id string) string {
	return 'vtok://recall/${id}'
}

// mcp_resources_list exposes every cached output as a resource.
fn mcp_resources_list(id json2.Any) string {
	mut resources := []McpResource{}
	for entry in cache.list() {
		resources << McpResource{
			uri:         mcp_resource_uri(entry.id)
			name:        entry.id
			description: entry.cmd
			mime_type:   'text/plain'
		}
	}
	return json2.encode(McpResourceListResponse{
		jsonrpc: '2.0'
		id:      id
		result:  McpResourceListResult{
			resources: resources
		}
	})
}

// mcp_resources_read returns the raw output behind a recall URI.
fn mcp_resources_read(id json2.Any, params map[string]json2.Any) string {
	uri := (params['uri'] or { json2.Any('') }).str()
	key := uri.all_after_last('/')
	text := cache.read(key) or { return mcp_error_line(id, -32602, 'Unknown resource: ${uri}') }
	return json2.encode(McpResourceReadResponse{
		jsonrpc: '2.0'
		id:      id
		result:  McpResourceReadResult{
			contents: [McpResourceContent{
				uri:       uri
				mime_type: 'text/plain'
				text:      text
			}]
		}
	})
}

// mcp_prompts_list serves the one built-in prompt.
fn mcp_prompts_list(id json2.Any) string {
	return json2.encode(McpPromptListResponse{
		jsonrpc: '2.0'
		id:      id
		result:  McpPromptListResult{
			prompts: [McpPrompt{
				name:        'compress-command'
				description: 'Ask vtok to compress the output of one command before it is read'
				arguments:   [McpPromptArgument{
					name:        'command'
					description: 'The shell command whose output should be compressed'
					required:    true
				}]
			}]
		}
	})
}

// mcp_prompts_get expands a prompt with its arguments.
fn mcp_prompts_get(id json2.Any, params map[string]json2.Any) string {
	name := (params['name'] or { json2.Any('') }).str()
	if name != 'compress-command' {
		return mcp_error_line(id, -32602, 'Unknown prompt: ${name}')
	}
	args := (params['arguments'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	command := (args['command'] or { json2.Any('') }).str()
	return json2.encode(McpPromptGetResponse{
		jsonrpc: '2.0'
		id:      id
		result:  McpPromptGetResult{
			description: 'Compress one command output'
			messages:    [McpPromptMessage{
				role:    'user'
				content: McpPromptMessageContent{
					typ:  'text'
					text: 'Run this through vtok and read only the compressed output: ${command}'
				}
			}]
		}
	})
}

fn mcp_error_line(id json2.Any, code int, message string) string {
	return json2.encode(McpErrorResponse{
		jsonrpc: '2.0'
		id:      id
		error:   McpRpcError{
			code:    code
			message: message
		}
	})
}

fn mcp_initialize(id json2.Any, params map[string]json2.Any) string {
	// The server answers with the revision it implements, whatever the client
	// asked for: the MCP lifecycle spec requires that, so the client knows
	// what it is talking to and can downgrade.
	_ := params
	return json2.encode(McpInitResponse{
		jsonrpc: '2.0'
		id:      id
		result:  McpInitResult{
			protocol_version: mcp_protocol_version
			capabilities:     map[string]json2.Any{
				'tools':     json2.Any(map[string]json2.Any{})
				'resources': json2.Any(map[string]json2.Any{})
				'prompts':   json2.Any(map[string]json2.Any{})
			}
			server_info:      McpServerInfo{
				name:    'vtok'
				version: version_number()
			}
		}
	})
}

// mcp_prop builds one JSON Schema property.
fn mcp_prop(typ string, description string) map[string]json2.Any {
	return {
		'type':        json2.Any(typ)
		'description': json2.Any(description)
	}
}

// mcp_object builds an object schema from properties and required names.
fn mcp_object(properties map[string]json2.Any, required []string) map[string]json2.Any {
	mut want := []json2.Any{}
	for name in required {
		want << json2.Any(name)
	}
	return {
		'type':       json2.Any('object')
		'properties': json2.Any(properties)
		'required':   json2.Any(want)
	}
}

// mcp_tools returns the tool catalog served over MCP.
fn mcp_tools() []McpTool {
	run_props := map[string]json2.Any{
		'command': json2.Any(map[string]json2.Any{
			'description': json2.Any('Command as an array of arguments, or one simple command string')
		})
		'bypass':  json2.Any(mcp_prop('boolean', 'Run without filtering, still counted'))
		'json':    json2.Any(mcp_prop('boolean', 'Return the JSON run envelope as text'))
	}
	recall_props := map[string]json2.Any{
		'id':    json2.Any(mcp_prop('string', 'Cache id; the newest entry when omitted'))
		'lines': json2.Any(mcp_prop('string', 'Line range FROM:TO'))
		'list':  json2.Any(mcp_prop('boolean', 'List cached entries instead'))
	}
	read_props := map[string]json2.Any{
		'path':  json2.Any(mcp_prop('string', 'File to read'))
		'full':  json2.Any(mcp_prop('boolean', 'Print every byte'))
		'lines': json2.Any(mcp_prop('string', 'Line range FROM:TO'))
	}
	stats_props := map[string]json2.Any{
		'mode':  json2.Any(mcp_prop('string', 'summary, json, daily, graph or history'))
		'limit': json2.Any(mcp_prop('integer', 'History rows to show'))
	}
	return [
		McpTool{
			name:         'run_command'
			description:  'Run a command and return its compressed output, exit code and byte counts.'
			input_schema: mcp_object(run_props, ['command'])
		},
		McpTool{
			name:         'recall'
			description:  'Print the raw output vtok cached for an earlier run, or a line range of it.'
			input_schema: mcp_object(recall_props, [])
		},
		McpTool{
			name:         'read'
			description:  'Read a file compactly: V declarations without bodies, other text as a head and tail window.'
			input_schema: mcp_object(read_props, ['path'])
		},
		McpTool{
			name:         'stats'
			description:  'Show what vtok saved: summary, JSON, daily, graph or history.'
			input_schema: mcp_object(stats_props, [])
		},
	]
}

fn mcp_tools_call(params map[string]json2.Any) McpCallResult {
	name := (params['name'] or { json2.Any('') }).str()
	args := (params['arguments'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	if name == 'run_command' {
		return mcp_run(args)
	}
	if name == 'recall' {
		return mcp_recall(args)
	}
	if name == 'read' {
		return mcp_read(args)
	}
	if name == 'stats' {
		return mcp_stats(args)
	}
	return mcp_tool_text('vtok: unknown tool: ${name}\n', true)
}

fn mcp_tool_text(text string, is_error bool) McpCallResult {
	return McpCallResult{
		content:  [McpContent{
			typ:  'text'
			text: text
		}]
		is_error: is_error
	}
}

fn mcp_tool_error(message string) McpCallResult {
	return mcp_tool_text('vtok: ${message}\n', true)
}

fn mcp_command_args(args map[string]json2.Any) ![]string {
	value := args['command'] or { return error('command is required') }
	if value is string {
		tokens, simple := split_command(value)
		if !simple || tokens.len == 0 {
			return error('command string must be one simple command')
		}
		return tokens
	}
	if value is []json2.Any {
		mut out := []string{}
		for item in value {
			if item is string {
				out << item
			} else {
				return error('command entries must be strings')
			}
		}
		if out.len == 0 {
			return error('command must not be empty')
		}
		return out
	}
	return error('command must be a string or an array of strings')
}

fn mcp_run(args map[string]json2.Any) McpCallResult {
	command := mcp_command_args(args) or { return mcp_tool_error(err.msg()) }
	bypass := (args['bypass'] or { json2.Any(false) }).bool()
	want_json := (args['json'] or { json2.Any(false) }).bool()
	outcome := run_outcome(command, RunOptions{
		bypass: bypass
	}) or { return mcp_tool_error(err.msg()) }
	mut text := outcome.text
	if want_json {
		text = json2.encode(outcome, escape_unicode: true)
	}
	return mcp_tool_text(text, outcome.exit != 0)
}

fn mcp_recall(args map[string]json2.Any) McpCallResult {
	mut argv := []string{}
	id := (args['id'] or { json2.Any('') }).str()
	if id != '' {
		argv << id
	}
	lines := (args['lines'] or { json2.Any('') }).str()
	if lines != '' {
		argv << '--lines'
		argv << lines
	}
	if (args['list'] or { json2.Any(false) }).bool() {
		argv << '--list'
	}
	outcome := recall_render(argv)
	return mcp_tool_text(outcome.text, outcome.error)
}

fn mcp_read(args map[string]json2.Any) McpCallResult {
	mut argv := []string{}
	path := (args['path'] or { json2.Any('') }).str()
	if path == '' {
		return mcp_tool_error('path is required')
	}
	argv << path
	if (args['full'] or { json2.Any(false) }).bool() {
		argv << '--full'
	}
	lines := (args['lines'] or { json2.Any('') }).str()
	if lines != '' {
		argv << '--lines'
		argv << lines
	}
	outcome := read_render(argv)
	return mcp_tool_text(outcome.text, outcome.error)
}

fn mcp_stats(args map[string]json2.Any) McpCallResult {
	records := stats.load()
	mode := (args['mode'] or { json2.Any('summary') }).str()
	limit := (args['limit'] or { json2.Any(stats.history_limit) }).int()
	est := token_estimator()
	text := match mode {
		'json' { stats.render_json_with(stats.summarize(records), est) }
		'daily' { stats.render_daily(records) }
		'graph' { stats.render_graph(records) }
		'history' { stats.render_history(records, limit) }
		else { stats.render_summary_with(stats.summarize(records), est) }
	}
	return mcp_tool_text(text + '\n', false)
}

# 官方文档：setup-server

> **抓取来源**：https://docs.browsermcp.io/setup-server
> **抓取日期**：2026-05-29
> **重新抓取**：跑 `scripts/refresh-docs.sh`

---

Set up MCP server

### Get Started

- 
Welcome

- 
Set up MCP server

- 
Set up extension

- 
Start automating

- 
Troubleshooting

- 
Changelog

## On this page

- Prerequisites
- Node.js

- Add MCP server
- Server config

Get Started

# Set up MCP server

## Documentation Index
Fetch the complete documentation index at: https://docs.browsermcp.io/llms.txt
Use this file to discover all available pages before exploring further.

## ​

Prerequisites

### ​

Node.js

You need to have Node.js installed to use the Browser MCP server.

## ​

Add MCP server

Add the MCP server config to an AI application that supports MCP.
Example applications that support MCP:

Cursor

- Open full Cursor settings

- Navigate to the “Tools” tab

- Click “New MCP server”

- Add the server config below

- Click the refresh button next to the “browsermcp” server to reload the server config

For more information, see Cursor’s MCP documentation.

Claude Desktop

See Claude’s MCP documentation
Claude Desktop currently has a
bug where MCP
servers are started twice. This will cause Claude to show an error when using
the Browser MCP server but it will still work.

Windsurf

See Windsurf’s MCP documentation

VS Code

See VS Code’s MCP documentation

### ​

Server config

```
`{
"mcpServers": {
"browsermcp": {
"command": "npx",
"args": ["@browsermcp/mcp@latest"]
}
}
}
`
```

WelcomeSet up extension
⌘I

Powered byThis documentation is built and hosted on Mintlify, a developer documentation platform

# 官方文档：troubleshooting

> **抓取来源**：https://docs.browsermcp.io/troubleshooting
> **抓取日期**：2026-05-29
> **重新抓取**：跑 `scripts/refresh-docs.sh`

---

Troubleshooting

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

- MCP server is not running
- Client closed

- Browser is not connected to the MCP server
- Other errors

Get Started

# Troubleshooting

## Documentation Index
Fetch the complete documentation index at: https://docs.browsermcp.io/llms.txt
Use this file to discover all available pages before exploring further.
If you get an error, it is generally because of one of the following:

- The MCP server is not running.

- The browser is not connected to the MCP server.

## ​

MCP server is not running

If the MCP server is not running, you will get errors when trying to run commands that use the MCP server.

Example (Cursor)

In order to run commands, the Browser MCP server must be running. View the list of MCP servers in your application to ensure that the Browser MCP server is running.

Disconnected server (Cursor)

If the server is not running, ensure the server shows “Enabled” and click the refresh button to reload the server.

Connected server (Cursor)

### ​

Client closed

If you see the message `Client closed` and clicking reload doesn’t fix it, try removing `@latest` from the MCP server config so that you are using the package as `@browsermcp/mcp` instead of `@browsermcp/mcp@latest`.

## ​

Browser is not connected to the MCP server

In order to connect the browser to the MCP server, install the Browser MCP extension and click the “Connect” button.

## ​

Other errors

If you encounter other errors, please file an issue on GitHub.
Start automatingChangelog
⌘I

Powered byThis documentation is built and hosted on Mintlify, a developer documentation platform

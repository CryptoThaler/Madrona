#!/usr/bin/env node

/**
 * Madrona MCP Bridge — Claude Code Integration
 *
 * Implements the Model Context Protocol (JSON-RPC 2.0 over stdio)
 * so Claude Code can call `madrona_approve` as a native tool.
 *
 * How it works:
 *   1. Claude Code spawns this process as an MCP server
 *   2. Claude sees `madrona_approve` in its tool list
 *   3. When Claude decides an action needs approval, it calls the tool
 *   4. This bridge POSTs to the Madrona middleware server
 *   5. Middleware pushes to Watch/iPhone via WebSocket
 *   6. User approves/denies on device
 *   7. Response flows back to Claude Code
 *
 * Usage in .claude/settings.json:
 * {
 *   "mcpServers": {
 *     "madrona": {
 *       "command": "node",
 *       "args": ["/path/to/MadronaServer/mcp-bridge.js"],
 *       "env": {
 *         "MADRONA_SERVER_URL": "http://localhost:3141",
 *         "MADRONA_API_KEY": "your-api-key"
 *       }
 *     }
 *   }
 * }
 */

const readline = require('readline');
const http = require('http');
const https = require('https');
const { URL } = require('url');

// ─── Configuration ───────────────────────────────────────────────────

const SERVER_URL = process.env.MADRONA_SERVER_URL || 'http://localhost:3141';
const API_KEY = process.env.MADRONA_API_KEY || 'dev-key';
const MCP_SERVER_NAME = 'madrona-hotl';
const MCP_SERVER_VERSION = '0.1.0';

// ─── MCP Protocol Implementation ────────────────────────────────────

const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout,
  terminal: false,
});

function sendResponse(response) {
  const json = JSON.stringify(response);
  process.stdout.write(json + '\n');
}

function sendError(id, code, message) {
  sendResponse({
    jsonrpc: '2.0',
    id,
    error: { code, message },
  });
}

// ─── Tool Definitions ────────────────────────────────────────────────

const TOOLS = [
  {
    name: 'madrona_approve',
    description:
      'Request human approval via Madrona on Apple Watch or iPhone. ' +
      'Use this BEFORE executing high-impact actions: deployments, ' +
      'sending emails, financial transactions, data mutations, or ' +
      'any irreversible operation. Blocks until the user approves ' +
      'or denies on their device. Returns { approved: bool, message?: string }.',
    inputSchema: {
      type: 'object',
      properties: {
        action: {
          type: 'string',
          description:
            'Short name of the action requiring approval (e.g., "Deploy v2.3.1 to production")',
        },
        detail: {
          type: 'string',
          description:
            'Detailed description of what will happen if approved. Include scope, impact, and any relevant context.',
        },
        urgency: {
          type: 'string',
          enum: ['Low', 'Standard', 'High', 'Critical'],
          default: 'Standard',
          description:
            'How urgent this approval is. Critical triggers priority alerts with stronger haptics on the watch.',
        },
        category: {
          type: 'string',
          enum: [
            'Communication',
            'Deployment',
            'Data',
            'Financial',
            'System',
            'General',
          ],
          default: 'General',
          description: 'Category of the action for visual grouping on the device.',
        },
      },
      required: ['action', 'detail'],
    },
  },
  {
    name: 'madrona_status',
    description:
      'Check Madrona server status and see how many approvals are pending. ' +
      'Use this to verify the HOTL system is online before requesting approval.',
    inputSchema: {
      type: 'object',
      properties: {},
    },
  },
  {
    name: 'madrona_history',
    description:
      'View recent approval history. Useful for checking if a similar ' +
      'action was recently approved or denied.',
    inputSchema: {
      type: 'object',
      properties: {
        limit: {
          type: 'number',
          default: 10,
          description: 'Number of recent approvals to return.',
        },
      },
    },
  },
];

// ─── HTTP Helper ─────────────────────────────────────────────────────

function makeRequest(method, path, body = null, timeout = 300000) {
  return new Promise((resolve, reject) => {
    const url = new URL(path, SERVER_URL);
    const isHttps = url.protocol === 'https:';
    const lib = isHttps ? https : http;

    const options = {
      hostname: url.hostname,
      port: url.port || (isHttps ? 443 : 80),
      path: url.pathname + url.search,
      method,
      headers: {
        'Content-Type': 'application/json',
        'X-API-Key': API_KEY,
        'User-Agent': `Madrona-MCP/${MCP_SERVER_VERSION}`,
      },
      timeout,
    };

    const req = lib.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => (data += chunk));
      res.on('end', () => {
        try {
          resolve({ status: res.statusCode, data: JSON.parse(data) });
        } catch {
          resolve({ status: res.statusCode, data });
        }
      });
    });

    req.on('error', reject);
    req.on('timeout', () => {
      req.destroy();
      reject(new Error('Request timed out'));
    });

    if (body) {
      req.write(JSON.stringify(body));
    }
    req.end();
  });
}

// ─── Tool Execution ──────────────────────────────────────────────────

async function executeApprove(args) {
  const { action, detail, urgency = 'Standard', category = 'General' } = args;

  if (!action || !detail) {
    return {
      content: [
        {
          type: 'text',
          text: 'Error: Both "action" and "detail" are required.',
        },
      ],
      isError: true,
    };
  }

  try {
    // POST to Madrona server — this long-polls until user responds
    const result = await makeRequest('POST', '/api/approvals', {
      action,
      detail,
      urgency,
      category,
      emoji: categoryEmoji(category),
      timeout: 300000, // 5 min
    });

    if (result.status === 200) {
      const { approved, message, respondedAt } = result.data;
      const status = approved ? '✅ APPROVED' : '❌ DENIED';

      return {
        content: [
          {
            type: 'text',
            text: [
              `${status}: ${action}`,
              message ? `User message: "${message}"` : null,
              `Responded at: ${respondedAt}`,
              '',
              approved
                ? 'You may proceed with the action.'
                : 'Do NOT proceed. The user has denied this action.',
            ]
              .filter(Boolean)
              .join('\n'),
          },
        ],
      };
    } else if (result.status === 408) {
      return {
        content: [
          {
            type: 'text',
            text: `⏰ TIMED OUT: No response received for "${action}". The user did not respond within the timeout window. Do NOT proceed — treat as denied.`,
          },
        ],
      };
    } else {
      return {
        content: [
          {
            type: 'text',
            text: `Error from Madrona server: ${JSON.stringify(result.data)}`,
          },
        ],
        isError: true,
      };
    }
  } catch (err) {
    return {
      content: [
        {
          type: 'text',
          text: `Failed to reach Madrona server at ${SERVER_URL}. Is the server running?\nError: ${err.message}\n\nStart it with: cd MadronaServer && npm start`,
        },
      ],
      isError: true,
    };
  }
}

async function executeStatus() {
  try {
    const result = await makeRequest('GET', '/api/status', null, 5000);

    if (result.status === 200) {
      const s = result.data;
      return {
        content: [
          {
            type: 'text',
            text: [
              '🌲 Madrona HOTL Server',
              `Status: Online`,
              `Uptime: ${Math.floor(s.uptime)}s`,
              `Pending approvals: ${s.pending}`,
              `Connected clients: ${s.clients} (Watch/iPhone)`,
              `History: ${s.history} completed`,
            ].join('\n'),
          },
        ],
      };
    }
    return {
      content: [{ type: 'text', text: 'Server returned unexpected status.' }],
      isError: true,
    };
  } catch (err) {
    return {
      content: [
        {
          type: 'text',
          text: `Madrona server is offline at ${SERVER_URL}.\nStart it with: cd MadronaServer && npm start`,
        },
      ],
      isError: true,
    };
  }
}

async function executeHistory(args) {
  const limit = args.limit || 10;
  try {
    const result = await makeRequest(
      'GET',
      `/api/approvals/history?limit=${limit}`,
      null,
      5000
    );

    if (result.status === 200 && Array.isArray(result.data)) {
      if (result.data.length === 0) {
        return {
          content: [{ type: 'text', text: 'No approval history yet.' }],
        };
      }
      const lines = result.data.map((h) => {
        const icon = h.status === 'approved' ? '✅' : '❌';
        return `${icon} ${h.action} — ${h.status} (${h.respondedAt || 'N/A'})`;
      });
      return {
        content: [{ type: 'text', text: lines.join('\n') }],
      };
    }
    return {
      content: [{ type: 'text', text: 'Failed to retrieve history.' }],
      isError: true,
    };
  } catch (err) {
    return {
      content: [
        { type: 'text', text: `Error fetching history: ${err.message}` },
      ],
      isError: true,
    };
  }
}

function categoryEmoji(category) {
  const map = {
    Communication: '📧',
    Deployment: '🚀',
    Data: '📊',
    Financial: '💰',
    System: '🔑',
    General: '🌲',
  };
  return map[category] || '🌲';
}

// ─── MCP Message Handler ─────────────────────────────────────────────

async function handleMessage(msg) {
  const { jsonrpc, id, method, params } = msg;

  if (jsonrpc !== '2.0') {
    return sendError(id, -32600, 'Invalid JSON-RPC version');
  }

  switch (method) {
    // ── Initialization ────────────────────────────

    case 'initialize':
      sendResponse({
        jsonrpc: '2.0',
        id,
        result: {
          protocolVersion: '2024-11-05',
          capabilities: {
            tools: {},
          },
          serverInfo: {
            name: MCP_SERVER_NAME,
            version: MCP_SERVER_VERSION,
          },
        },
      });
      break;

    case 'notifications/initialized':
      // Client confirmed init — no response needed
      break;

    // ── Tool Discovery ────────────────────────────

    case 'tools/list':
      sendResponse({
        jsonrpc: '2.0',
        id,
        result: {
          tools: TOOLS,
        },
      });
      break;

    // ── Tool Execution ────────────────────────────

    case 'tools/call': {
      const toolName = params?.name;
      const toolArgs = params?.arguments || {};

      let result;

      switch (toolName) {
        case 'madrona_approve':
          result = await executeApprove(toolArgs);
          break;
        case 'madrona_status':
          result = await executeStatus();
          break;
        case 'madrona_history':
          result = await executeHistory(toolArgs);
          break;
        default:
          return sendError(id, -32601, `Unknown tool: ${toolName}`);
      }

      sendResponse({ jsonrpc: '2.0', id, result });
      break;
    }

    // ── Resource/Prompt stubs ─────────────────────

    case 'resources/list':
      sendResponse({
        jsonrpc: '2.0',
        id,
        result: { resources: [] },
      });
      break;

    case 'prompts/list':
      sendResponse({
        jsonrpc: '2.0',
        id,
        result: { prompts: [] },
      });
      break;

    // ── Unknown method ────────────────────────────

    default:
      sendError(id, -32601, `Method not found: ${method}`);
  }
}

// ─── Main Loop ───────────────────────────────────────────────────────

rl.on('line', async (line) => {
  try {
    const msg = JSON.parse(line.trim());
    await handleMessage(msg);
  } catch (err) {
    sendError(null, -32700, `Parse error: ${err.message}`);
  }
});

rl.on('close', () => {
  process.exit(0);
});

// Prevent unhandled rejections from crashing the bridge
process.on('unhandledRejection', (err) => {
  process.stderr.write(`[madrona-mcp] Unhandled: ${err.message}\n`);
});

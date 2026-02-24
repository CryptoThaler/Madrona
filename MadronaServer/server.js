/**
 * Madrona Middleware Server
 *
 * Bridges AI agents (Claude Code, Codex, OpenClaw) to the Madrona
 * Apple Watch/iPhone app via REST + WebSocket.
 *
 * Flow:
 *   Agent → POST /api/approvals → Server stores request
 *   Server → WebSocket push → iPhone/Watch app
 *   User responds → POST /api/approvals/:id/respond
 *   Server → resolves waiting agent promise
 *
 * Port: 3141 (pi backwards — Madrona is a tree)
 */

const express = require('express');
const http = require('http');
const { WebSocketServer } = require('ws');
const { v4: uuidv4 } = require('uuid');
const cors = require('cors');

const app = express();
const server = http.createServer(app);
const wss = new WebSocketServer({ server, path: '/ws' });

app.use(cors());
app.use(express.json());

// ─── State ───────────────────────────────────────────────────────────

const pendingApprovals = new Map();  // id → { request, resolve, reject, timeout }
const connectedClients = new Set();  // WebSocket connections
const approvalHistory = [];          // Completed approvals

// ─── Auth Middleware ─────────────────────────────────────────────────

function authenticate(req, res, next) {
  const key = req.headers['x-api-key'];
  // In production: validate against stored keys
  if (!key) {
    return res.status(401).json({ error: 'API key required' });
  }
  next();
}

// ─── REST API ────────────────────────────────────────────────────────

/**
 * POST /api/approvals
 * Agent submits an action for user approval.
 * Returns when user responds (long-poll) or times out.
 *
 * Body: { action, detail, urgency?, category?, emoji?, timeout? }
 * Response: { approved, message?, responseMode }
 */
app.post('/api/approvals', authenticate, (req, res) => {
  const {
    action,
    detail,
    urgency = 'Standard',
    category = 'General',
    emoji = '🌲',
    timeout = 300000  // 5 min default
  } = req.body;

  if (!action || !detail) {
    return res.status(400).json({ error: 'action and detail are required' });
  }

  const id = uuidv4();
  const request = {
    id,
    agentName: 'Madrona',
    action,
    detail,
    urgency,
    category,
    emoji,
    timestamp: new Date().toISOString(),
    status: 'pending'
  };

  console.log(`📥 New approval request: ${action} [${id.slice(0, 8)}]`);

  // Create a promise that resolves when user responds
  const approvalPromise = new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      pendingApprovals.delete(id);
      reject(new Error('Approval timed out'));
    }, timeout);

    pendingApprovals.set(id, { request, resolve, reject, timeout: timer });
  });

  // Push to all connected clients via WebSocket
  broadcastToClients({
    type: 'new_approval',
    data: request
  });

  // Long-poll: wait for user response
  approvalPromise
    .then(decision => {
      console.log(`✅ ${action} → ${decision.approved ? 'APPROVED' : 'DENIED'}`);
      res.json({
        id,
        approved: decision.approved,
        message: decision.message || null,
        responseMode: decision.responseMode || 'tap',
        respondedAt: new Date().toISOString()
      });
    })
    .catch(err => {
      console.log(`⏰ ${action} → TIMED OUT`);
      res.status(408).json({ id, error: 'Approval timed out', expired: true });
    });
});

/**
 * GET /api/approvals
 * List all pending approval requests.
 */
app.get('/api/approvals', authenticate, (req, res) => {
  const pending = Array.from(pendingApprovals.values()).map(p => p.request);
  res.json(pending);
});

/**
 * GET /api/approvals/history
 * List completed approvals.
 */
app.get('/api/approvals/history', authenticate, (req, res) => {
  res.json(approvalHistory.slice(0, 50));
});

/**
 * POST /api/approvals/:id/respond
 * User submits approval/denial decision.
 *
 * Body: { approved: bool, message?: string, responseMode?: string }
 */
app.post('/api/approvals/:id/respond', authenticate, (req, res) => {
  const { id } = req.params;
  const { approved, message, responseMode = 'tap' } = req.body;

  const entry = pendingApprovals.get(id);
  if (!entry) {
    return res.status(404).json({ error: 'Approval request not found or expired' });
  }

  // Clear timeout
  clearTimeout(entry.timeout);

  // Record in history
  const historyEntry = {
    ...entry.request,
    status: approved ? 'approved' : 'denied',
    decision: { approved, message, responseMode },
    respondedAt: new Date().toISOString()
  };
  approvalHistory.unshift(historyEntry);

  // Resolve the waiting agent request
  entry.resolve({ approved, message, responseMode });
  pendingApprovals.delete(id);

  // Broadcast update to all clients
  broadcastToClients({
    type: 'approval_resolved',
    data: historyEntry
  });

  console.log(`📤 Response sent for [${id.slice(0, 8)}]: ${approved ? '✅' : '❌'}`);
  res.json({ success: true, id });
});

/**
 * GET /api/status
 * Server health check.
 */
app.get('/api/status', (req, res) => {
  res.json({
    server: 'Madrona HOTL Middleware',
    version: '0.1.0',
    uptime: process.uptime(),
    pending: pendingApprovals.size,
    clients: connectedClients.size,
    history: approvalHistory.length
  });
});

// ─── WebSocket ───────────────────────────────────────────────────────

wss.on('connection', (ws, req) => {
  console.log(`🔌 Client connected (${connectedClients.size + 1} total)`);
  connectedClients.add(ws);

  // Send current pending approvals on connect
  const pending = Array.from(pendingApprovals.values()).map(p => p.request);
  ws.send(JSON.stringify({ type: 'sync', data: pending }));

  ws.on('message', (data) => {
    try {
      const msg = JSON.parse(data);

      // Client can respond via WebSocket too
      if (msg.type === 'respond' && msg.requestId) {
        const entry = pendingApprovals.get(msg.requestId);
        if (entry) {
          clearTimeout(entry.timeout);
          entry.resolve({
            approved: msg.approved,
            message: msg.message,
            responseMode: msg.responseMode || 'tap'
          });
          pendingApprovals.delete(msg.requestId);

          const historyEntry = {
            ...entry.request,
            status: msg.approved ? 'approved' : 'denied',
            decision: msg,
            respondedAt: new Date().toISOString()
          };
          approvalHistory.unshift(historyEntry);

          broadcastToClients({
            type: 'approval_resolved',
            data: historyEntry
          });
        }
      }
    } catch (e) {
      // Ignore malformed messages
    }
  });

  ws.on('close', () => {
    connectedClients.delete(ws);
    console.log(`🔌 Client disconnected (${connectedClients.size} remaining)`);
  });

  ws.on('error', () => {
    connectedClients.delete(ws);
  });
});

function broadcastToClients(message) {
  const payload = JSON.stringify(message);
  for (const client of connectedClients) {
    if (client.readyState === 1) { // WebSocket.OPEN
      client.send(payload);
    }
  }
}

// ─── Claude Code MCP Integration Endpoint ────────────────────────────

/**
 * POST /api/mcp/approve
 * Simplified endpoint for Claude Code MCP tool integration.
 * Blocks until user approves or denies on Watch/iPhone.
 *
 * Body: { action, detail, urgency? }
 * Response: { approved, message? }
 */
app.post('/api/mcp/approve', authenticate, (req, res) => {
  const { action, detail, urgency = 'Standard' } = req.body;

  if (!action) {
    return res.status(400).json({ error: 'action is required' });
  }

  const id = uuidv4();
  const request = {
    id,
    agentName: 'Claude Code',
    action,
    detail: detail || action,
    urgency,
    category: 'System',
    emoji: '🤖',
    timestamp: new Date().toISOString(),
    status: 'pending'
  };

  console.log(`🤖 MCP approval request: ${action}`);

  const approvalPromise = new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      pendingApprovals.delete(id);
      reject(new Error('Approval timed out'));
    }, 120000); // 2 min for MCP

    pendingApprovals.set(id, { request, resolve, reject, timeout: timer });
  });

  broadcastToClients({ type: 'new_approval', data: request });

  approvalPromise
    .then(decision => {
      res.json({ approved: decision.approved, message: decision.message });
    })
    .catch(() => {
      res.status(408).json({ approved: false, error: 'Timed out waiting for approval' });
    });
});

// ─── Start Server ────────────────────────────────────────────────────

const PORT = process.env.PORT || 3141;

server.listen(PORT, () => {
  console.log(`
  ╔══════════════════════════════════════════╗
  ║         🌲  MADRONA HOTL Server          ║
  ║                                          ║
  ║  REST API:   http://localhost:${PORT}/api  ║
  ║  WebSocket:  ws://localhost:${PORT}/ws     ║
  ║  Status:     http://localhost:${PORT}/api/status  ║
  ║                                          ║
  ║  MCP Endpoint: POST /api/mcp/approve     ║
  ╚══════════════════════════════════════════╝
  `);
});

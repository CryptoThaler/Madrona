# Madrona Agent Adapters

Connect **any AI agent** to Madrona HOTL approval on Apple Watch / iPhone.

## Adapters

### 1. Claude Code (MCP Bridge)

```bash
# Start the Madrona server
cd MadronaServer && npm start

# In your Claude Code settings (~/.claude/settings.json):
{
  "mcpServers": {
    "madrona": {
      "command": "node",
      "args": ["/absolute/path/to/MadronaServer/mcp-bridge.js"],
      "env": {
        "MADRONA_SERVER_URL": "http://localhost:3141",
        "MADRONA_API_KEY": "your-api-key"
      }
    }
  }
}
```

Claude Code will see three tools:
- `madrona_approve` — request HOTL approval (blocks until response)
- `madrona_status` — check server health
- `madrona_history` — view recent decisions

### 2. OpenRouter (Any Model)

```javascript
const { MadronaOpenRouter } = require('./adapters/openrouter');

const agent = new MadronaOpenRouter({
  openRouterKey: process.env.OPENROUTER_API_KEY,
  madronaUrl: 'http://localhost:3141',
  gatedTools: ['send_email', 'deploy', 'delete_records'],
});

const result = await agent.chat({
  model: 'anthropic/claude-sonnet-4',
  messages: [{ role: 'user', content: 'Deploy the latest build' }],
  tools: [/* your tool definitions */],
});
// Tool calls to gated tools will be routed through Madrona
```

### 3. OpenAI / Codex

```javascript
const { MadronaCodex } = require('./adapters/codex');

const agent = new MadronaCodex({
  openaiKey: process.env.OPENAI_API_KEY,
  madronaUrl: 'http://localhost:3141',
});

const result = await agent.run({
  model: 'gpt-4o',
  messages: [...],
  tools: [...],
  gatedTools: ['execute_code', 'write_file'],
  onToolCall: async (name, args) => {
    // Your tool execution logic
    return { result: 'done' };
  },
});
```

### 4. Generic Webhook (Any System)

```javascript
// Express middleware
const { madronaGate } = require('./adapters/webhook');

app.post('/api/deploy', madronaGate({
  action: (req) => `Deploy ${req.body.version}`,
  detail: (req) => `Deploying to ${req.body.env}`,
  urgency: 'High',
  category: 'Deployment',
}), (req, res) => {
  // Only runs if user approved on Watch/iPhone
  res.json({ deployed: true });
});

// Standalone function
const { requestApproval } = require('./adapters/webhook');
const decision = await requestApproval({
  action: 'Delete all staging data',
  detail: 'Purging 50k records from staging DB',
  urgency: 'Critical',
});
if (decision.approved) { /* proceed */ }
```

## Architecture

```
Agent (Claude/GPT/Llama/Custom)
  │
  ├── MCP Bridge ──────┐
  ├── OpenRouter Adapter ──┤
  ├── Codex Adapter ───────┤
  └── Webhook ─────────────┤
                           │
                    Madrona Server (port 3141)
                    REST + WebSocket
                           │
                    ┌──────┴──────┐
                    │             │
              iPhone App    Watch App
              (Dashboard)   (Approve)
```

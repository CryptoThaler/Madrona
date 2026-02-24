/**
 * Madrona OpenRouter Adapter
 *
 * Middleware that intercepts OpenRouter API tool calls and routes
 * approval requests through Madrona HOTL before execution.
 *
 * Works with ANY model on OpenRouter (Claude, GPT-4, Llama, Mistral, etc.)
 *
 * Usage:
 *   const { MadronaOpenRouter } = require('./adapters/openrouter');
 *   const agent = new MadronaOpenRouter({
 *     openRouterKey: process.env.OPENROUTER_API_KEY,
 *     madronaUrl: 'http://localhost:3141',
 *     madronaKey: 'your-key',
 *   });
 *
 *   const result = await agent.chat({
 *     model: 'anthropic/claude-sonnet-4',
 *     messages: [...],
 *     gatedTools: ['send_email', 'deploy', 'delete_records'],
 *   });
 */

const https = require('https');
const http = require('http');
const { URL } = require('url');

class MadronaOpenRouter {
  constructor(config) {
    this.openRouterKey = config.openRouterKey;
    this.openRouterBase = config.openRouterBase || 'https://openrouter.ai/api/v1';
    this.madronaUrl = config.madronaUrl || 'http://localhost:3141';
    this.madronaKey = config.madronaKey || 'dev-key';
    this.appName = config.appName || 'Madrona HOTL';

    // Tools that require HOTL approval before execution
    this.gatedTools = new Set(config.gatedTools || []);

    // All tools always gated (safety net)
    this.alwaysGated = new Set(config.alwaysGated || [
      'send_email',
      'deploy',
      'delete',
      'purchase',
      'transfer_funds',
      'modify_permissions',
    ]);
  }

  /**
   * Chat completion with HOTL gating.
   * When the model calls a gated tool, Madrona intercepts and
   * waits for human approval before allowing execution.
   */
  async chat({ model, messages, tools = [], gatedTools = [], ...rest }) {
    // Merge gated tool lists
    const allGated = new Set([
      ...this.gatedTools,
      ...this.alwaysGated,
      ...gatedTools,
    ]);

    // Inject Madrona awareness into system prompt
    const systemMsg = {
      role: 'system',
      content:
        'You are an AI assistant with HOTL (Human-on-the-Loop) approval. ' +
        'High-impact actions will be routed to the user\'s Apple Watch or iPhone for approval. ' +
        'Always describe what you intend to do before calling tools. ' +
        `Gated tools requiring approval: ${[...allGated].join(', ')}`,
    };

    const augmentedMessages = [systemMsg, ...messages];

    // Call OpenRouter
    const response = await this._openRouterRequest('/chat/completions', {
      model,
      messages: augmentedMessages,
      tools,
      ...rest,
    });

    // Check for tool calls
    const choice = response.choices?.[0];
    if (!choice?.message?.tool_calls) {
      return response; // No tool calls — pass through
    }

    // Process tool calls — gate those that need approval
    const processedCalls = [];

    for (const toolCall of choice.message.tool_calls) {
      const toolName = toolCall.function?.name;

      if (allGated.has(toolName)) {
        // ── Route through Madrona HOTL ────────────
        const args = JSON.parse(toolCall.function.arguments || '{}');

        const approval = await this._requestApproval({
          action: `${toolName}(${this._summarizeArgs(args)})`,
          detail: `Model wants to call tool "${toolName}" with arguments: ${JSON.stringify(args, null, 2)}`,
          urgency: this._inferUrgency(toolName),
          category: this._inferCategory(toolName),
        });

        processedCalls.push({
          ...toolCall,
          _madrona: {
            approved: approval.approved,
            message: approval.message,
            gated: true,
          },
        });

        if (!approval.approved) {
          // Add denial context for the model
          processedCalls[processedCalls.length - 1]._madrona.denialResponse = {
            role: 'tool',
            tool_call_id: toolCall.id,
            content: JSON.stringify({
              error: 'HOTL_DENIED',
              message: approval.message || 'User denied this action on their device.',
              suggestion: 'Ask the user for an alternative approach.',
            }),
          };
        }
      } else {
        processedCalls.push({
          ...toolCall,
          _madrona: { approved: true, gated: false },
        });
      }
    }

    // Attach processed calls to response
    response.choices[0].message.tool_calls = processedCalls;
    response._madrona = {
      gatedCalls: processedCalls.filter((c) => c._madrona?.gated).length,
      approved: processedCalls.filter((c) => c._madrona?.approved).length,
      denied: processedCalls.filter((c) => !c._madrona?.approved).length,
    };

    return response;
  }

  /**
   * Request approval from Madrona server
   */
  async _requestApproval({ action, detail, urgency, category }) {
    try {
      const result = await this._httpRequest(
        'POST',
        `${this.madronaUrl}/api/approvals`,
        {
          action,
          detail,
          urgency,
          category,
          emoji: '🤖',
          timeout: 120000,
        },
        { 'X-API-Key': this.madronaKey }
      );

      return {
        approved: result.approved ?? false,
        message: result.message || null,
      };
    } catch (err) {
      // If server is unreachable, deny by default (fail-safe)
      console.error(`[Madrona] Approval request failed: ${err.message}`);
      return {
        approved: false,
        message: `HOTL server unreachable: ${err.message}. Denying by default.`,
      };
    }
  }

  /**
   * Call OpenRouter API
   */
  async _openRouterRequest(path, body) {
    return this._httpRequest(
      'POST',
      `${this.openRouterBase}${path}`,
      body,
      {
        Authorization: `Bearer ${this.openRouterKey}`,
        'HTTP-Referer': 'https://github.com/CryptoThaler/Madrona',
        'X-Title': this.appName,
      }
    );
  }

  /**
   * Generic HTTP request helper
   */
  _httpRequest(method, urlStr, body, extraHeaders = {}) {
    return new Promise((resolve, reject) => {
      const url = new URL(urlStr);
      const lib = url.protocol === 'https:' ? https : http;

      const options = {
        hostname: url.hostname,
        port: url.port || (url.protocol === 'https:' ? 443 : 80),
        path: url.pathname + url.search,
        method,
        headers: {
          'Content-Type': 'application/json',
          ...extraHeaders,
        },
        timeout: 300000,
      };

      const req = lib.request(options, (res) => {
        let data = '';
        res.on('data', (chunk) => (data += chunk));
        res.on('end', () => {
          try {
            resolve(JSON.parse(data));
          } catch {
            reject(new Error(`Invalid JSON response: ${data.slice(0, 200)}`));
          }
        });
      });

      req.on('error', reject);
      req.on('timeout', () => {
        req.destroy();
        reject(new Error('Request timed out'));
      });

      if (body) req.write(JSON.stringify(body));
      req.end();
    });
  }

  /**
   * Summarize tool arguments for human-readable approval card
   */
  _summarizeArgs(args) {
    const parts = Object.entries(args)
      .slice(0, 3)
      .map(([k, v]) => {
        const val = typeof v === 'string' ? v.slice(0, 40) : JSON.stringify(v).slice(0, 40);
        return `${k}: ${val}`;
      });
    return parts.join(', ');
  }

  /**
   * Infer urgency from tool name
   */
  _inferUrgency(toolName) {
    const critical = ['deploy', 'delete', 'transfer_funds', 'modify_permissions'];
    const high = ['send_email', 'purchase', 'update_production'];
    if (critical.some((t) => toolName.includes(t))) return 'Critical';
    if (high.some((t) => toolName.includes(t))) return 'High';
    return 'Standard';
  }

  /**
   * Infer category from tool name
   */
  _inferCategory(toolName) {
    if (toolName.includes('email') || toolName.includes('message') || toolName.includes('notify'))
      return 'Communication';
    if (toolName.includes('deploy') || toolName.includes('build') || toolName.includes('release'))
      return 'Deployment';
    if (toolName.includes('data') || toolName.includes('export') || toolName.includes('query'))
      return 'Data';
    if (toolName.includes('pay') || toolName.includes('purchase') || toolName.includes('fund'))
      return 'Financial';
    if (toolName.includes('perm') || toolName.includes('key') || toolName.includes('auth'))
      return 'System';
    return 'General';
  }
}

module.exports = { MadronaOpenRouter };

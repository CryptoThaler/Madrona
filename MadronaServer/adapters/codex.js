/**
 * Madrona Codex/OpenAI Adapter
 *
 * Wraps OpenAI's API (including Codex agent) with HOTL approval gating.
 * Works with GPT-4, o-series, and any OpenAI-compatible endpoint.
 *
 * Usage:
 *   const { MadronaCodex } = require('./adapters/codex');
 *   const agent = new MadronaCodex({
 *     openaiKey: process.env.OPENAI_API_KEY,
 *     madronaUrl: 'http://localhost:3141',
 *   });
 *
 *   const result = await agent.run({
 *     model: 'gpt-4o',
 *     messages: [...],
 *     tools: [...],
 *     gatedTools: ['execute_code', 'write_file', 'run_command'],
 *   });
 */

const https = require('https');
const http = require('http');
const { URL } = require('url');

class MadronaCodex {
  constructor(config) {
    this.openaiKey = config.openaiKey;
    this.openaiBase = config.openaiBase || 'https://api.openai.com/v1';
    this.madronaUrl = config.madronaUrl || 'http://localhost:3141';
    this.madronaKey = config.madronaKey || 'dev-key';
    this.gatedTools = new Set(config.gatedTools || []);
  }

  /**
   * Run a chat completion with HOTL approval loop.
   * Automatically re-prompts when tool calls are denied.
   */
  async run({ model, messages, tools = [], gatedTools = [], maxTurns = 10, onToolCall }) {
    const allGated = new Set([...this.gatedTools, ...gatedTools]);
    let currentMessages = [...messages];
    let turns = 0;

    while (turns < maxTurns) {
      turns++;

      const response = await this._openaiRequest('/chat/completions', {
        model,
        messages: currentMessages,
        tools,
      });

      const choice = response.choices?.[0];
      if (!choice) break;

      // If no tool calls, we're done
      if (choice.finish_reason === 'stop' || !choice.message.tool_calls) {
        return {
          message: choice.message,
          turns,
          history: currentMessages,
        };
      }

      // Process tool calls
      currentMessages.push(choice.message);

      for (const toolCall of choice.message.tool_calls) {
        const toolName = toolCall.function?.name;
        const args = JSON.parse(toolCall.function.arguments || '{}');

        if (allGated.has(toolName)) {
          // ── HOTL Gate ──
          const approval = await this._requestApproval(toolName, args);

          if (approval.approved) {
            // Execute the tool
            const result = onToolCall
              ? await onToolCall(toolName, args)
              : { executed: true, note: 'Tool execution not implemented in adapter' };

            currentMessages.push({
              role: 'tool',
              tool_call_id: toolCall.id,
              content: JSON.stringify(result),
            });
          } else {
            // Tool denied — feed denial back to model
            currentMessages.push({
              role: 'tool',
              tool_call_id: toolCall.id,
              content: JSON.stringify({
                error: 'PERMISSION_DENIED',
                reason: approval.message || 'User denied this action via Madrona HOTL',
                action_required: 'Explain to the user what happened and suggest alternatives',
              }),
            });
          }
        } else {
          // Non-gated tool — execute directly
          const result = onToolCall
            ? await onToolCall(toolName, args)
            : { executed: true };

          currentMessages.push({
            role: 'tool',
            tool_call_id: toolCall.id,
            content: JSON.stringify(result),
          });
        }
      }
    }

    return {
      message: { role: 'assistant', content: 'Max turns reached.' },
      turns,
      history: currentMessages,
    };
  }

  /**
   * Request approval from Madrona
   */
  async _requestApproval(toolName, args) {
    try {
      const detail = Object.entries(args)
        .map(([k, v]) => `${k}: ${typeof v === 'string' ? v : JSON.stringify(v)}`)
        .join('\n');

      const result = await this._httpRequest(
        'POST',
        `${this.madronaUrl}/api/approvals`,
        {
          action: toolName,
          detail: `Tool call: ${toolName}\n\n${detail}`,
          urgency: 'Standard',
          category: 'System',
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
      return { approved: false, message: `HOTL unavailable: ${err.message}` };
    }
  }

  async _openaiRequest(path, body) {
    return this._httpRequest('POST', `${this.openaiBase}${path}`, body, {
      Authorization: `Bearer ${this.openaiKey}`,
    });
  }

  _httpRequest(method, urlStr, body, extraHeaders = {}) {
    return new Promise((resolve, reject) => {
      const url = new URL(urlStr);
      const lib = url.protocol === 'https:' ? https : http;
      const options = {
        hostname: url.hostname,
        port: url.port || (url.protocol === 'https:' ? 443 : 80),
        path: url.pathname + url.search,
        method,
        headers: { 'Content-Type': 'application/json', ...extraHeaders },
        timeout: 300000,
      };
      const req = lib.request(options, (res) => {
        let data = '';
        res.on('data', (chunk) => (data += chunk));
        res.on('end', () => {
          try { resolve(JSON.parse(data)); }
          catch { reject(new Error(`Invalid JSON: ${data.slice(0, 200)}`)); }
        });
      });
      req.on('error', reject);
      req.on('timeout', () => { req.destroy(); reject(new Error('Timeout')); });
      if (body) req.write(JSON.stringify(body));
      req.end();
    });
  }
}

module.exports = { MadronaCodex };

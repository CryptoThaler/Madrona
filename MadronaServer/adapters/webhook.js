/**
 * Madrona Generic Webhook Adapter
 *
 * Universal adapter for ANY agent/system that can make HTTP calls.
 * Express middleware that adds HOTL gating to your existing API.
 *
 * Usage (Express):
 *   const { madronaGate } = require('./adapters/webhook');
 *
 *   // Gate a specific route
 *   app.post('/api/deploy', madronaGate({
 *     action: (req) => `Deploy ${req.body.version}`,
 *     detail: (req) => `Deploying ${req.body.version} to ${req.body.env}`,
 *     urgency: 'High',
 *     category: 'Deployment',
 *   }), (req, res) => {
 *     // Only executes if user approved on Watch/iPhone
 *     performDeploy(req.body);
 *     res.json({ success: true });
 *   });
 *
 * Usage (Standalone):
 *   const { requestApproval } = require('./adapters/webhook');
 *   const decision = await requestApproval({
 *     action: 'Delete all records',
 *     detail: 'Purging staging database',
 *     urgency: 'Critical',
 *   });
 *   if (decision.approved) { ... }
 */

const http = require('http');
const https = require('https');
const { URL } = require('url');

const MADRONA_URL = process.env.MADRONA_SERVER_URL || 'http://localhost:3141';
const MADRONA_KEY = process.env.MADRONA_API_KEY || 'dev-key';

/**
 * Standalone function: request approval and wait for response.
 */
async function requestApproval({
  action,
  detail,
  urgency = 'Standard',
  category = 'General',
  emoji = '🌲',
  timeout = 120000,
  serverUrl = MADRONA_URL,
  apiKey = MADRONA_KEY,
}) {
  const url = new URL('/api/approvals', serverUrl);
  const lib = url.protocol === 'https:' ? https : http;

  return new Promise((resolve, reject) => {
    const options = {
      hostname: url.hostname,
      port: url.port || (url.protocol === 'https:' ? 443 : 80),
      path: url.pathname,
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-API-Key': apiKey,
      },
      timeout: timeout + 5000, // HTTP timeout slightly longer than approval timeout
    };

    const req = lib.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => (data += chunk));
      res.on('end', () => {
        try {
          const result = JSON.parse(data);

          if (res.statusCode === 200) {
            resolve({
              approved: result.approved,
              message: result.message || null,
              respondedAt: result.respondedAt,
            });
          } else if (res.statusCode === 408) {
            resolve({
              approved: false,
              message: 'Approval timed out — no response from user',
              timedOut: true,
            });
          } else {
            reject(new Error(`Madrona server error ${res.statusCode}: ${data}`));
          }
        } catch (e) {
          reject(new Error(`Invalid response from Madrona: ${data.slice(0, 200)}`));
        }
      });
    });

    req.on('error', reject);
    req.on('timeout', () => {
      req.destroy();
      resolve({ approved: false, message: 'HTTP timeout', timedOut: true });
    });

    req.write(
      JSON.stringify({ action, detail, urgency, category, emoji, timeout })
    );
    req.end();
  });
}

/**
 * Express middleware: gates a route with Madrona HOTL approval.
 *
 * Options:
 *   action:   string | (req) => string  — what's being approved
 *   detail:   string | (req) => string  — description
 *   urgency:  string — Low/Standard/High/Critical
 *   category: string — Communication/Deployment/Data/Financial/System/General
 *   onDeny:   (req, res, decision) => void — custom denial handler
 */
function madronaGate(options = {}) {
  return async (req, res, next) => {
    const action =
      typeof options.action === 'function'
        ? options.action(req)
        : options.action || `${req.method} ${req.path}`;

    const detail =
      typeof options.detail === 'function'
        ? options.detail(req)
        : options.detail || JSON.stringify(req.body || {}).slice(0, 500);

    try {
      const decision = await requestApproval({
        action,
        detail,
        urgency: options.urgency || 'Standard',
        category: options.category || 'General',
      });

      if (decision.approved) {
        // Attach decision to request for downstream use
        req.madronaApproval = decision;
        next();
      } else {
        if (options.onDeny) {
          options.onDeny(req, res, decision);
        } else {
          res.status(403).json({
            error: 'HOTL_DENIED',
            message: decision.message || 'Action denied by user',
            timedOut: decision.timedOut || false,
          });
        }
      }
    } catch (err) {
      // Fail-safe: deny if Madrona is unreachable
      res.status(503).json({
        error: 'HOTL_UNAVAILABLE',
        message: `Madrona HOTL server unreachable: ${err.message}`,
      });
    }
  };
}

module.exports = { requestApproval, madronaGate };

import http from 'node:http';
import { isValidUUID, validateGoalPayload } from './validation.js';

const MAX_BODY_BYTES = 1024 * 1024; // 1 MB

function sendJSON(res, statusCode, payload, corsOrigin) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'Access-Control-Allow-Origin': corsOrigin,
    'Access-Control-Allow-Methods': 'GET,POST,PUT,PATCH,DELETE,OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type,Accept',
  });
  res.end(body);
}

function sendNoContent(res, corsOrigin) {
  res.writeHead(204, {
    'Access-Control-Allow-Origin': corsOrigin,
    'Access-Control-Allow-Methods': 'GET,POST,PUT,PATCH,DELETE,OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type,Accept',
  });
  res.end();
}

function readJSONBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let totalBytes = 0;

    req.on('data', (chunk) => {
      totalBytes += chunk.length;
      if (totalBytes > MAX_BODY_BYTES) {
        const error = new Error('Request body exceeds 1 MB limit.');
        error.statusCode = 413;
        reject(error);
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });

    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8').trim();
      if (!raw) {
        const error = new Error('Request body is required.');
        error.statusCode = 400;
        reject(error);
        return;
      }
      try {
        resolve(JSON.parse(raw));
      } catch {
        const error = new Error('Invalid JSON payload.');
        error.statusCode = 400;
        reject(error);
      }
    });

    req.on('error', reject);
  });
}

export function createApp(store, { corsOrigin = '*' } = {}) {
  return http.createServer(async (req, res) => {
    try {
      const method = req.method ?? 'GET';
      const url = new URL(req.url ?? '/', 'http://localhost');
      const pathname = url.pathname;

      if (method === 'OPTIONS') {
        sendNoContent(res, corsOrigin);
        return;
      }

      if (method === 'GET' && pathname === '/health') {
        sendJSON(res, 200, { status: 'ok', timestamp: new Date().toISOString() }, corsOrigin);
        return;
      }

      if (method === 'GET' && pathname === '/api/v1/summary') {
        sendJSON(res, 200, store.summary(), corsOrigin);
        return;
      }

      if (pathname === '/api/v1/goals') {
        if (method === 'GET') {
          sendJSON(res, 200, { goals: store.list() }, corsOrigin);
          return;
        }

        if (method === 'POST') {
          const body = await readJSONBody(req);
          const validated = validateGoalPayload(body);
          if (!validated.ok) {
            sendJSON(res, 400, { error: validated.error }, corsOrigin);
            return;
          }
          const created = store.create(validated.goal);
          sendJSON(res, 201, { goal: created }, corsOrigin);
          return;
        }

        if (method === 'PUT') {
          const body = await readJSONBody(req);
          if (!body || !Array.isArray(body.goals)) {
            sendJSON(res, 400, { error: 'Request body must include a goals array.' }, corsOrigin);
            return;
          }
          const validatedGoals = [];
          for (const item of body.goals) {
            const validated = validateGoalPayload(item);
            if (!validated.ok) {
              sendJSON(res, 400, { error: validated.error }, corsOrigin);
              return;
            }
            validatedGoals.push(validated.goal);
          }
          const replaced = store.replaceAll(validatedGoals);
          sendJSON(res, 200, { goals: replaced }, corsOrigin);
          return;
        }
      }

      if (method === 'POST' && pathname === '/api/v1/goals/reset') {
        sendJSON(res, 200, { goals: store.resetAll() }, corsOrigin);
        return;
      }

      const toggleMatch = pathname.match(/^\/api\/v1\/goals\/([^/]+)\/toggle$/);
      if (toggleMatch && method === 'PATCH') {
        const id = decodeURIComponent(toggleMatch[1]);
        if (!isValidUUID(id)) {
          sendJSON(res, 400, { error: 'Invalid goal id format.' }, corsOrigin);
          return;
        }
        const toggled = store.toggle(id);
        if (!toggled) {
          sendJSON(res, 404, { error: 'Goal not found.' }, corsOrigin);
          return;
        }
        sendJSON(res, 200, { goal: toggled }, corsOrigin);
        return;
      }

      const goalMatch = pathname.match(/^\/api\/v1\/goals\/([^/]+)$/);
      if (goalMatch) {
        const id = decodeURIComponent(goalMatch[1]);
        if (!isValidUUID(id)) {
          sendJSON(res, 400, { error: 'Invalid goal id format.' }, corsOrigin);
          return;
        }

        if (method === 'GET') {
          const goal = store.getById(id);
          if (!goal) {
            sendJSON(res, 404, { error: 'Goal not found.' }, corsOrigin);
            return;
          }
          sendJSON(res, 200, { goal }, corsOrigin);
          return;
        }

        if (method === 'PUT') {
          const body = await readJSONBody(req);
          const validated = validateGoalPayload(body, { fallbackID: id });
          if (!validated.ok) {
            sendJSON(res, 400, { error: validated.error }, corsOrigin);
            return;
          }
          const updated = store.update(id, validated.goal);
          if (!updated) {
            sendJSON(res, 404, { error: 'Goal not found.' }, corsOrigin);
            return;
          }
          sendJSON(res, 200, { goal: updated }, corsOrigin);
          return;
        }

        if (method === 'DELETE') {
          const deleted = store.delete(id);
          if (!deleted) {
            sendJSON(res, 404, { error: 'Goal not found.' }, corsOrigin);
            return;
          }
          sendNoContent(res, corsOrigin);
          return;
        }
      }

      sendJSON(res, 404, { error: 'Not found.' }, corsOrigin);
    } catch (error) {
      const statusCode = Number.isInteger(error?.statusCode) ? error.statusCode : 500;
      const message = statusCode === 500 ? 'Internal server error.' : error.message;
      sendJSON(res, statusCode, { error: message }, corsOrigin);
    }
  });
}

import { describe, it, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { GoalStore } from '../src/store.js';
import { createApp } from '../src/app.js';

describe('FitTrack REST API', () => {
  let tempDir;
  let dataFile;
  let server;
  let baseURL;

  beforeEach(async () => {
    tempDir = fs.mkdtempSync(path.join(os.tmpdir(), 'fittrack-api-test-'));
    dataFile = path.join(tempDir, 'goals.json');
    const store = new GoalStore(dataFile);
    server = createApp(store);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const address = server.address();
    baseURL = `http://127.0.0.1:${address.port}`;
  });

  afterEach(async () => {
    await new Promise((resolve) => server.close(resolve));
    fs.rmSync(tempDir, { recursive: true, force: true });
  });

  it('serves health check and seeded sample goals', async () => {
    const healthRes = await fetch(`${baseURL}/health`);
    assert.equal(healthRes.status, 200);
    const health = await healthRes.json();
    assert.equal(health.status, 'ok');

    const goalsRes = await fetch(`${baseURL}/api/v1/goals`);
    assert.equal(goalsRes.status, 200);
    const { goals } = await goalsRes.json();
    assert.equal(goals.length, 3);
    assert.equal(goals[0].title, 'Morning Walk');
    assert.equal(goals[0].category, 'Walking');

    const summaryRes = await fetch(`${baseURL}/api/v1/summary`);
    assert.equal(summaryRes.status, 200);
    const summary = await summaryRes.json();
    assert.equal(summary.totalGoals, 3);
    assert.equal(summary.completedGoals, 1);
    assert.equal(summary.totalTargetMinutes, 100);
    assert.equal(summary.completedCalories, 180);
    assert.equal(summary.totalTargetCalories, 840);
  });

  it('supports create, update, toggle, reset, and delete lifecycle', async () => {
    const createRes = await fetch(`${baseURL}/api/v1/goals`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: '  Core Circuit  ',
        category: 'Strength',
        targetMinutes: 20,
        targetCalories: 150,
        isCompleted: false,
      }),
    });
    assert.equal(createRes.status, 201);
    const { goal: created } = await createRes.json();
    assert.equal(created.title, 'Core Circuit');
    assert.equal(created.isCompleted, false);

    // Toggle using lowercase UUID to verify case-insensitive matching
    const toggleRes = await fetch(`${baseURL}/api/v1/goals/${created.id.toLowerCase()}/toggle`, {
      method: 'PATCH',
    });
    assert.equal(toggleRes.status, 200);
    const { goal: toggled } = await toggleRes.json();
    assert.equal(toggled.isCompleted, true);

    const updateRes = await fetch(`${baseURL}/api/v1/goals/${created.id}`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: 'Core & Mobility',
        category: 'Strength',
        targetMinutes: 35,
        targetCalories: 220,
        isCompleted: true,
      }),
    });
    assert.equal(updateRes.status, 200);
    const { goal: updated } = await updateRes.json();
    assert.equal(updated.title, 'Core & Mobility');
    assert.equal(updated.targetMinutes, 35);

    const resetRes = await fetch(`${baseURL}/api/v1/goals/reset`, { method: 'POST' });
    assert.equal(resetRes.status, 200);
    const { goals: afterReset } = await resetRes.json();
    assert.ok(afterReset.every((g) => g.isCompleted === false));

    const deleteRes = await fetch(`${baseURL}/api/v1/goals/${created.id}`, { method: 'DELETE' });
    assert.equal(deleteRes.status, 204);

    const missingRes = await fetch(`${baseURL}/api/v1/goals/${created.id}`);
    assert.equal(missingRes.status, 404);
  });

  it('rejects invalid payloads and malformed JSON cleanly', async () => {
    const badMinutes = await fetch(`${baseURL}/api/v1/goals`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: 'Too Long',
        category: 'Running',
        targetMinutes: 1441,
        targetCalories: 200,
      }),
    });
    assert.equal(badMinutes.status, 400);
    assert.match((await badMinutes.json()).error, /Minutes must be between 1 and 1440/);

    const badCategory = await fetch(`${baseURL}/api/v1/goals`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        title: 'Swim',
        category: 'Swimming',
        targetMinutes: 30,
        targetCalories: 300,
      }),
    });
    assert.equal(badCategory.status, 400);

    const badJSON = await fetch(`${baseURL}/api/v1/goals`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: '{not valid json',
    });
    assert.equal(badJSON.status, 400);
  });

  it('supports bulk replace for push sync and persists across reloads', async () => {
    const customGoal = {
      id: '11111111-2222-4333-8444-555555555555',
      title: 'Hill Sprints',
      category: 'Running',
      targetMinutes: 25,
      targetCalories: 320,
      isCompleted: true,
    };

    const replaceRes = await fetch(`${baseURL}/api/v1/goals`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ goals: [customGoal] }),
    });
    assert.equal(replaceRes.status, 200);

    // Reload from disk in a brand-new GoalStore instance
    const reloaded = new GoalStore(dataFile);
    assert.deepEqual(reloaded.list(), [customGoal]);
  });

  it('rejects duplicate ids on POST and bulk PUT', async () => {
    const id = '99999999-2222-4333-8444-555555555555';
    const payload = {
      id,
      title: 'Walk',
      category: 'Walking',
      targetMinutes: 20,
      targetCalories: 100,
      isCompleted: false,
    };

    const first = await fetch(`${baseURL}/api/v1/goals`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });
    assert.equal(first.status, 201);

    const duplicate = await fetch(`${baseURL}/api/v1/goals`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });
    assert.equal(duplicate.status, 409);

    const bulkDup = await fetch(`${baseURL}/api/v1/goals`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ goals: [payload, { ...payload, id: id.toLowerCase() }] }),
    });
    assert.equal(bulkDup.status, 400);
  });
});

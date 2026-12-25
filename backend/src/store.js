import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

export function createSampleGoals() {
  return [
    {
      id: 'E621E1F8-C36C-495A-93FC-0C247A3E6E5F',
      title: 'Morning Walk',
      category: 'Walking',
      targetMinutes: 30,
      targetCalories: 180,
      isCompleted: true,
    },
    {
      id: '3D8F14A2-7A1E-4D62-9B83-2A9E7C4D1052',
      title: 'Evening Cycle',
      category: 'Cycling',
      targetMinutes: 45,
      targetCalories: 360,
      isCompleted: false,
    },
    {
      id: 'A4C92B10-5E1F-49E1-8C44-91D3E8F2B710',
      title: 'Tempo Run',
      category: 'Running',
      targetMinutes: 25,
      targetCalories: 300,
      isCompleted: false,
    },
  ];
}

export class GoalStore {
  constructor(filePath) {
    this.filePath = filePath;
    this.goals = [];
    this.load();
  }

  load() {
    if (!fs.existsSync(this.filePath)) {
      this.goals = createSampleGoals();
      this.save();
      return;
    }

    const raw = fs.readFileSync(this.filePath, 'utf8');
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) {
      throw new Error(`Invalid goals data file format at ${this.filePath}`);
    }
    this.goals = parsed;
  }

  save() {
    const dir = path.dirname(this.filePath);
    fs.mkdirSync(dir, { recursive: true });
    const tmpPath = `${this.filePath}.${process.pid}.${Date.now()}.tmp`;
    fs.writeFileSync(tmpPath, JSON.stringify(this.goals, null, 2), 'utf8');
    fs.renameSync(tmpPath, this.filePath);
  }

  list() {
    return this.goals;
  }

  findIndexById(id) {
    const needle = id.toLowerCase();
    return this.goals.findIndex((goal) => goal.id.toLowerCase() === needle);
  }

  getById(id) {
    const idx = this.findIndexById(id);
    return idx === -1 ? null : this.goals[idx];
  }

  create(goalInput) {
    const id = (goalInput.id ?? crypto.randomUUID()).toUpperCase();
    if (this.findIndexById(id) !== -1) {
      const error = new Error('A goal with this id already exists.');
      error.statusCode = 409;
      throw error;
    }

    const goal = {
      id,
      title: goalInput.title,
      category: goalInput.category,
      targetMinutes: goalInput.targetMinutes,
      targetCalories: goalInput.targetCalories,
      isCompleted: Boolean(goalInput.isCompleted),
    };
    this.goals.push(goal);
    this.save();
    return goal;
  }

  update(id, goalInput) {
    const idx = this.findIndexById(id);
    if (idx === -1) return null;

    const existing = this.goals[idx];
    const updated = {
      id: existing.id,
      title: goalInput.title,
      category: goalInput.category,
      targetMinutes: goalInput.targetMinutes,
      targetCalories: goalInput.targetCalories,
      isCompleted: Boolean(goalInput.isCompleted),
    };
    this.goals[idx] = updated;
    this.save();
    return updated;
  }

  toggle(id) {
    const idx = this.findIndexById(id);
    if (idx === -1) return null;

    this.goals[idx] = {
      ...this.goals[idx],
      isCompleted: !this.goals[idx].isCompleted,
    };
    this.save();
    return this.goals[idx];
  }

  delete(id) {
    const idx = this.findIndexById(id);
    if (idx === -1) return false;

    this.goals.splice(idx, 1);
    this.save();
    return true;
  }

  replaceAll(newGoals) {
    const seen = new Set();
    const normalized = newGoals.map((goalInput) => {
      const id = (goalInput.id ?? crypto.randomUUID()).toUpperCase();
      const key = id.toLowerCase();
      if (seen.has(key)) {
        const error = new Error(`Duplicate goal id in payload: ${id}`);
        error.statusCode = 400;
        throw error;
      }
      seen.add(key);
      return {
        id,
        title: goalInput.title,
        category: goalInput.category,
        targetMinutes: goalInput.targetMinutes,
        targetCalories: goalInput.targetCalories,
        isCompleted: Boolean(goalInput.isCompleted),
      };
    });

    this.goals = normalized;
    this.save();
    return this.goals;
  }

  resetAll() {
    this.goals = this.goals.map((goal) => ({ ...goal, isCompleted: false }));
    this.save();
    return this.goals;
  }

  summary() {
    const totalGoals = this.goals.length;
    const completed = this.goals.filter((goal) => goal.isCompleted);
    const completedGoals = completed.length;
    const totalTargetMinutes = this.goals.reduce((sum, goal) => sum + goal.targetMinutes, 0);
    const completedCalories = completed.reduce((sum, goal) => sum + goal.targetCalories, 0);
    const totalTargetCalories = this.goals.reduce((sum, goal) => sum + goal.targetCalories, 0);

    return {
      totalGoals,
      completedGoals,
      completionRatio: totalGoals === 0 ? 0 : completedGoals / totalGoals,
      totalTargetMinutes,
      completedCalories,
      totalTargetCalories,
    };
  }
}

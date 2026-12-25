import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { GoalStore } from './store.js';
import { createApp } from './app.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const port = Number.parseInt(process.env.PORT ?? '3000', 10);
const host = process.env.HOST ?? '127.0.0.1';
const dataFile = process.env.DATA_FILE
  ? path.resolve(process.env.DATA_FILE)
  : path.join(__dirname, '..', 'data', 'goals.json');
const corsOrigin = process.env.CORS_ORIGIN ?? '*';

const store = new GoalStore(dataFile);
const server = createApp(store, { corsOrigin });

server.listen(port, host, () => {
  console.log(`FitTrack API listening at http://${host}:${port}`);
  console.log(`Data file: ${dataFile}`);
});

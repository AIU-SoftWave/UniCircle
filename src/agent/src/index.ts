/**
 * Entry point for the UniCircle In-App AI Agent container (ADR-007).
 *
 * Configuration comes from environment variables (see `config.ts`). The
 * service listens on `AGENT_PORT` (default 8091) behind Caddy on `app_net`.
 */

import { loadConfig } from './config.js';
import { createApp } from './server.js';

function main(): void {
  const config = loadConfig();
  const app = createApp(config);

  const server = app.listen(config.port, '0.0.0.0', () => {
    process.stdout.write(
      `${JSON.stringify({ event: 'agent_server_started', port: config.port, model: config.llmModel })}\n`,
    );
  });

  const shutdown = (signal: string): void => {
    process.stdout.write(`${JSON.stringify({ event: 'agent_server_stopping', signal })}\n`);
    server.close(() => {
      process.exit(0);
    });
    setTimeout(() => process.exit(1), 10_000).unref();
  };

  process.once('SIGTERM', () => shutdown('SIGTERM'));
  process.once('SIGINT', () => shutdown('SIGINT'));
}

try {
  main();
} catch (error) {
  process.stderr.write(
    `${JSON.stringify({ event: 'agent_server_failed', message: error instanceof Error ? error.message : 'unknown error' })}\n`,
  );
  process.exit(1);
}

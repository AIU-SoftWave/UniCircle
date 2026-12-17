/**
 * Entry point for the UniCircle Remote MCP Server container (ADR-005).
 *
 * Configuration comes from the environment (see `config.ts`); the process
 * listens on `MCP_PORT` (default 8090) and is meant to run behind Caddy on
 * the `app_net` Docker network only (compose wiring in #72).
 */

import { loadConfig } from './config.js';
import { createApp } from './server.js';

function main(): void {
  const config = loadConfig();
  const app = createApp(config);

  const server = app.listen(config.port, '0.0.0.0', () => {
    process.stdout.write(
      `${JSON.stringify({ event: 'mcp_server_started', port: config.port })}\n`,
    );
  });

  const shutdown = (signal: string): void => {
    process.stdout.write(`${JSON.stringify({ event: 'mcp_server_stopping', signal })}\n`);
    server.close(() => {
      process.exit(0);
    });
    // Do not hang forever on open connections.
    setTimeout(() => process.exit(1), 10_000).unref();
  };

  process.once('SIGTERM', () => shutdown('SIGTERM'));
  process.once('SIGINT', () => shutdown('SIGINT'));
}

try {
  main();
} catch (error) {
  // Configuration errors never contain secrets; print the message only.
  process.stderr.write(
    `${JSON.stringify({ event: 'mcp_server_failed', message: error instanceof Error ? error.message : 'unknown error' })}\n`,
  );
  process.exit(1);
}

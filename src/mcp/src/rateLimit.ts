/**
 * Small fixed-window rate limiter (per client IP) for `/mcp`.
 *
 * A dedicated dependency-free limiter keeps the container surface minimal and
 * lets tests inject a clock. Behind Caddy, Express `trust proxy` resolves the
 * real client address from `X-Forwarded-For`.
 */

import type { NextFunction, Request, RequestHandler, Response } from 'express';

export interface RateLimiterOptions {
  /** Maximum requests allowed per key per window. */
  limit: number;
  /** Window length in milliseconds. */
  windowMs: number;
  /** Injectable clock (milliseconds) for deterministic tests. */
  now?: () => number;
}

interface Bucket {
  count: number;
  resetAt: number;
}

const MAX_TRACKED_KEYS = 10_000;

function pruneExpired(buckets: Map<string, Bucket>, nowMs: number): void {
  for (const [key, bucket] of buckets) {
    if (bucket.resetAt <= nowMs) buckets.delete(key);
  }
}

export function createRateLimiter(options: RateLimiterOptions): RequestHandler {
  const now = options.now ?? Date.now;
  const buckets = new Map<string, Bucket>();

  return function rateLimiter(req: Request, res: Response, next: NextFunction): void {
    const key = req.ip ?? req.socket.remoteAddress ?? 'unknown';
    const nowMs = now();

    let bucket = buckets.get(key);
    if (bucket === undefined || bucket.resetAt <= nowMs) {
      if (buckets.size >= MAX_TRACKED_KEYS) pruneExpired(buckets, nowMs);
      bucket = { count: 0, resetAt: nowMs + options.windowMs };
      buckets.set(key, bucket);
    }
    bucket.count += 1;

    const resetSeconds = Math.max(1, Math.ceil((bucket.resetAt - nowMs) / 1000));
    res.setHeader('RateLimit-Limit', String(options.limit));
    res.setHeader('RateLimit-Remaining', String(Math.max(0, options.limit - bucket.count)));
    res.setHeader('RateLimit-Reset', String(resetSeconds));

    if (bucket.count > options.limit) {
      res.setHeader('Retry-After', String(resetSeconds));
      res.status(429).json({
        error: { code: 'RATE_LIMITED', message: 'Too many requests. Try again later.' },
      });
      return;
    }
    next();
  };
}

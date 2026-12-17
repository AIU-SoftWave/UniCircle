import { describe, expect, it } from 'vitest';
import { CONFIG_DEFAULTS, loadConfig } from '../src/config.js';
import { availabilitySummary } from '../src/tools.js';
import type { ActivityRecord } from '../src/apiClient.js';

describe('loadConfig', () => {
  it('applies ADR-005 defaults for an empty environment', () => {
    expect(loadConfig({})).toEqual({
      port: CONFIG_DEFAULTS.MCP_PORT,
      apiBaseUrl: CONFIG_DEFAULTS.MCP_API_BASE_URL,
      requestTimeoutMs: CONFIG_DEFAULTS.MCP_REQUEST_TIMEOUT_MS,
      maxBodyBytes: CONFIG_DEFAULTS.MCP_MAX_BODY_BYTES,
      rateLimitPerMin: CONFIG_DEFAULTS.MCP_RATE_LIMIT_PER_MIN,
    });
  });

  it('reads overrides and normalizes the API base URL', () => {
    const config = loadConfig({
      MCP_PORT: '9000',
      MCP_API_BASE_URL: 'http://api:8080/api/',
      MCP_REQUEST_TIMEOUT_MS: '5000',
      MCP_MAX_BODY_BYTES: '2048',
      MCP_RATE_LIMIT_PER_MIN: '30',
    });
    expect(config).toEqual({
      port: 9000,
      apiBaseUrl: 'http://api:8080/api',
      requestTimeoutMs: 5000,
      maxBodyBytes: 2048,
      rateLimitPerMin: 30,
    });
  });

  it.each([
    ['MCP_PORT', 'not-a-number'],
    ['MCP_PORT', '0'],
    ['MCP_PORT', '70000'],
    ['MCP_REQUEST_TIMEOUT_MS', '10'],
    ['MCP_MAX_BODY_BYTES', '-1'],
    ['MCP_RATE_LIMIT_PER_MIN', '0'],
  ])('rejects invalid %s=%s', (name, value) => {
    expect(() => loadConfig({ [name]: value })).toThrow(new RegExp(name));
  });

  it('rejects a non-absolute or non-http API base URL', () => {
    expect(() => loadConfig({ MCP_API_BASE_URL: 'api:8080' })).toThrow(/MCP_API_BASE_URL/);
    expect(() => loadConfig({ MCP_API_BASE_URL: 'ftp://api:8080/api' })).toThrow(/MCP_API_BASE_URL/);
  });
});

describe('availabilitySummary', () => {
  const activity: ActivityRecord = {
    id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    student_family_id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    title: 'Synthetic Hackathon Event',
    starts_at: '2026-12-20T09:00:00Z',
    ends_at: '2026-12-20T17:00:00Z',
    venue: 'Campus Hall A',
    seat_capacity: 100,
    registered_count: 100,
    status: 'published',
  };

  it('uses remaining_seats from the API when present', () => {
    expect(availabilitySummary({ ...activity, remaining_seats: 97 }).spots_remaining).toBe(97);
  });

  it('falls back to capacity minus registered, never negative', () => {
    expect(availabilitySummary(activity).spots_remaining).toBe(0);
    expect(availabilitySummary({ ...activity, registered_count: 3 }).spots_remaining).toBe(97);
  });
});

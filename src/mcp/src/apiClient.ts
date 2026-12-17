/**
 * HTTP client for the UniCircle Application API.
 *
 * STRICT BOUNDARY (`.agents/rules/mcp-security-standards.md`): this module is
 * the only way the MCP server reaches application data. There is deliberately
 * no database driver, connection string or shared data network here - every
 * read and write goes through the public HTTP API using the *caller's* bearer
 * token, which is never logged or stored.
 */

export interface CallerIdentity {
  /** Synthetic user UUID returned by `GET /api/users/me`. */
  id: string;
  /** Role returned by `GET /api/users/me` (`student`, `organizer`, `admin`). */
  role: string;
}

/** Non-2xx response from the Application API (already normalized to an error code). */
export class ApiHttpError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
  ) {
    super(message);
    this.name = 'ApiHttpError';
  }
}

/** The Application API could not be reached or did not answer in time. */
export class ApiUnavailableError extends Error {
  constructor(
    readonly code: 'UPSTREAM_TIMEOUT' | 'UPSTREAM_UNAVAILABLE' | 'UPSTREAM_CONTRACT',
    message: string,
  ) {
    super(message);
    this.name = 'ApiUnavailableError';
  }
}

export interface SearchActivitiesQuery {
  q?: string | undefined;
  category?: string | undefined;
  family_id?: string | undefined;
  status?: string | undefined;
  limit?: number | undefined;
  from?: string | undefined;
  to?: string | undefined;
  offset?: number | undefined;
}

export interface ActivityRecord {
  id: string;
  student_family_id: string;
  title: string;
  starts_at: string;
  ends_at: string;
  venue: string;
  seat_capacity: number;
  registered_count: number;
  remaining_seats?: number;
  status: string;
}

export interface RegistrationCreated {
  registration_id: string;
  activity_id: string;
  status: string;
}

export interface ApiClientOptions {
  baseUrl: string;
  token: string;
  timeoutMs: number;
  fetchImpl?: typeof fetch;
}

const MAX_ERROR_MESSAGE = 300;

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

/** Extracts the SRS §5.3 error envelope without ever echoing unbounded upstream text. */
function readErrorEnvelope(body: unknown, status: number): { code: string; message: string } {
  if (isRecord(body) && isRecord(body.error)) {
    const code = typeof body.error.code === 'string' ? body.error.code : `HTTP_${status}`;
    const message =
      typeof body.error.message === 'string' && body.error.message.length > 0
        ? body.error.message.slice(0, MAX_ERROR_MESSAGE)
        : `The UniCircle API returned HTTP ${status}.`;
    return { code, message };
  }
  return { code: `HTTP_${status}`, message: `The UniCircle API returned HTTP ${status}.` };
}

function isAbortError(error: unknown): boolean {
  return (
    (error instanceof DOMException && error.name === 'TimeoutError') ||
    (isRecord(error) && (error.name === 'TimeoutError' || error.name === 'AbortError'))
  );
}

export class UniCircleApiClient {
  private readonly baseUrl: string;
  private readonly token: string;
  private readonly timeoutMs: number;
  private readonly fetchImpl: typeof fetch;

  constructor(options: ApiClientOptions) {
    this.baseUrl = options.baseUrl.replace(/\/+$/, '');
    this.token = options.token;
    this.timeoutMs = options.timeoutMs;
    this.fetchImpl = options.fetchImpl ?? fetch;
  }

  /** `GET /api/users/me` - authenticates the caller and returns only non-PII identity fields. */
  async getMe(): Promise<CallerIdentity> {
    const body = await this.request('GET', '/users/me');
    if (!isRecord(body) || typeof body.id !== 'string' || body.id.length === 0 || typeof body.role !== 'string') {
      throw new ApiUnavailableError('UPSTREAM_CONTRACT', 'The UniCircle API returned an unexpected user profile.');
    }
    return { id: body.id, role: body.role };
  }

  /** `GET /api/activities` - published activities visible to the caller. */
  async listActivities(query: SearchActivitiesQuery = {}): Promise<unknown> {
    return this.request('GET', '/activities', { query: this.queryOf(query) });
  }

  /** `GET /api/activities/{activityId}` - details with seat capacity counters. */
  async getActivity(activityId: string): Promise<ActivityRecord> {
    const body = await this.request('GET', `/activities/${encodeURIComponent(activityId)}`);
    if (!isRecord(body) || typeof body.id !== 'string' || typeof body.title !== 'string') {
      throw new ApiUnavailableError('UPSTREAM_CONTRACT', 'The UniCircle API returned an unexpected activity.');
    }
    return body as unknown as ActivityRecord;
  }

  /** `GET /api/users/me/registrations` - the caller's own registrations (Student only). */
  async listMyRegistrations(): Promise<unknown> {
    return this.request('GET', '/users/me/registrations');
  }

  /** `POST /api/activities/{activityId}/registrations` - Student + `read_write` scope. */
  async registerForActivity(activityId: string): Promise<RegistrationCreated> {
    const body = await this.request('POST', `/activities/${encodeURIComponent(activityId)}/registrations`, {
      body: {},
    });
    if (!isRecord(body) || typeof body.registration_id !== 'string' || typeof body.status !== 'string') {
      throw new ApiUnavailableError('UPSTREAM_CONTRACT', 'The UniCircle API returned an unexpected registration.');
    }
    return {
      registration_id: body.registration_id,
      activity_id: typeof body.activity_id === 'string' ? body.activity_id : activityId,
      status: body.status,
    };
  }

  /** `DELETE /api/registrations/{registrationId}` - Student owner + `read_write` scope. */
  async cancelRegistration(registrationId: string): Promise<void> {
    await this.request('DELETE', `/registrations/${encodeURIComponent(registrationId)}`);
  }

  private queryOf(query: SearchActivitiesQuery): Record<string, string | number | undefined> {
    const allowed: (keyof SearchActivitiesQuery)[] = [
      'q',
      'category',
      'family_id',
      'status',
      'limit',
      'from',
      'to',
      'offset',
    ];
    const result: Record<string, string | number | undefined> = {};
    for (const key of allowed) {
      const value = query[key];
      if (value !== undefined) result[key] = value;
    }
    return result;
  }

  private async request(
    method: 'GET' | 'POST' | 'DELETE',
    path: string,
    options: { query?: Record<string, string | number | undefined>; body?: unknown } = {},
  ): Promise<unknown> {
    const url = new URL(`${this.baseUrl}${path}`);
    for (const [key, value] of Object.entries(options.query ?? {})) {
      if (value !== undefined) url.searchParams.set(key, String(value));
    }

    const headers: Record<string, string> = {
      accept: 'application/json',
      authorization: `Bearer ${this.token}`,
    };
    if (options.body !== undefined) headers['content-type'] = 'application/json';

    let response: Response;
    try {
      response = await this.fetchImpl(url, {
        method,
        headers,
        body: options.body === undefined ? undefined : JSON.stringify(options.body),
        signal: AbortSignal.timeout(this.timeoutMs),
      });
    } catch (error) {
      if (isAbortError(error)) {
        throw new ApiUnavailableError(
          'UPSTREAM_TIMEOUT',
          `The UniCircle API did not respond within ${this.timeoutMs} ms.`,
        );
      }
      throw new ApiUnavailableError('UPSTREAM_UNAVAILABLE', 'The UniCircle API is unreachable.');
    }

    if (response.status === 204) return undefined;

    let text: string;
    try {
      text = await response.text();
    } catch (error) {
      if (isAbortError(error)) {
        throw new ApiUnavailableError(
          'UPSTREAM_TIMEOUT',
          `The UniCircle API did not respond within ${this.timeoutMs} ms.`,
        );
      }
      throw new ApiUnavailableError('UPSTREAM_UNAVAILABLE', 'The UniCircle API response could not be read.');
    }

    let parsed: unknown;
    try {
      parsed = text.length > 0 ? JSON.parse(text) : undefined;
    } catch {
      parsed = undefined;
    }

    if (!response.ok) {
      const { code, message } = readErrorEnvelope(parsed, response.status);
      throw new ApiHttpError(response.status, code, message);
    }
    return parsed;
  }
}

import type {
  Activity,
  ActivityListParams,
  ApiErrorBody,
  AttachmentItem,
  AttachmentUploadUrlRequest,
  CreateActivityRequest,
  CsrfResponse,
  CvUploadUrlRequest,
  DownloadUrlResponse,
  ErrorEnvelope,
  LoginRequest,
  LoginResponse,
  PageResponse,
  PresignedPostResponse,
  RegistrationResponse,
  RosterExportResponse,
  StudentFamily,
  StudentRegistrationItem,
  UpdateActivityRequest,
  User,
} from './types';

const CSRF_HEADER_NAME = 'X-CSRF-TOKEN';

// Stored in memory only (never localStorage, per ADR-004).
let csrfToken: string | null = null;

export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly details?: { field: string; message: string }[];

  constructor(status: number, body: ApiErrorBody) {
    super(body.message);
    this.name = 'ApiError';
    this.status = status;
    this.code = body.code;
    this.details = body.details;
  }
}

export function setCsrfToken(token: string | null): void {
  csrfToken = token;
}

export function clearCsrfToken(): void {
  csrfToken = null;
}

function isMutatingMethod(method: string): boolean {
  const upper = method.toUpperCase();
  return upper !== 'GET' && upper !== 'HEAD' && upper !== 'OPTIONS' && upper !== 'TRACE';
}

async function parseError(res: Response): Promise<ApiError> {
  try {
    const data = (await res.json()) as Partial<ErrorEnvelope>;
    if (data.error && typeof data.error.code === 'string' && typeof data.error.message === 'string') {
      return new ApiError(res.status, data.error);
    }
  } catch {
    // Response was not JSON; fall back to status text.
  }
  return new ApiError(res.status, {
    code: `HTTP_${res.status}`,
    message: res.statusText || `Request failed with status ${res.status}.`,
  });
}

async function fetchCsrfToken(): Promise<string> {
  const res = await fetch('/api/auth/csrf', {
    method: 'GET',
    credentials: 'include',
    headers: { Accept: 'application/json' },
  });
  if (!res.ok) {
    throw await parseError(res);
  }
  const data = (await res.json()) as CsrfResponse;
  csrfToken = data.csrf_token;
  return data.csrf_token;
}

interface RequestOptions {
  method?: string;
  body?: unknown;
  skipCsrf?: boolean;
  retriedCsrf?: boolean;
}

async function apiRequest<T>(path: string, options: RequestOptions = {}): Promise<T> {
  const method = options.method ?? 'GET';
  const headers: Record<string, string> = {
    Accept: 'application/json',
  };

  if (options.body !== undefined) {
    headers['Content-Type'] = 'application/json';
  }

  if (isMutatingMethod(method) && !options.skipCsrf) {
    const token = csrfToken ?? (await fetchCsrfToken());
    headers[CSRF_HEADER_NAME] = token;
  }

  const res = await fetch(path, {
    method,
    credentials: 'include',
    headers,
    body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
  });

  if (!res.ok) {
    const err = await parseError(res);
    // If the CSRF token rotated (e.g. after session refresh), fetch a fresh token and retry once.
    if (
      err.status === 403 &&
      err.code === 'CSRF_TOKEN_INVALID' &&
      isMutatingMethod(method) &&
      !options.skipCsrf &&
      !options.retriedCsrf
    ) {
      await fetchCsrfToken();
      return apiRequest<T>(path, { ...options, retriedCsrf: true });
    }
    throw err;
  }

  if (res.status === 204) {
    return undefined as T;
  }

  return (await res.json()) as T;
}

/**
 * Direct browser upload to Amazon S3 using a presigned POST policy (SRS §4.2, §5.1).
 * Never sends cookies or X-CSRF-TOKEN to S3.
 */
export async function uploadToPresignedPost(
  uploadUrl: string,
  fields: Record<string, string>,
  file: File,
): Promise<void> {
  const form = new FormData();
  for (const [key, value] of Object.entries(fields)) {
    form.append(key, value);
  }
  // S3 requires the file field to be appended last.
  form.append('file', file);

  const res = await fetch(uploadUrl, {
    method: 'POST',
    body: form,
  });

  if (!res.ok) {
    throw new ApiError(res.status, {
      code: 'S3_UPLOAD_FAILED',
      message: `Direct S3 upload failed with HTTP ${res.status}. Verify file type and size limits.`,
    });
  }
}

export function isEndpointUnavailable(err: unknown): boolean {
  return err instanceof ApiError && (err.status === 404 || err.status === 405 || err.status === 501);
}

// ============================================================================
// Auth API (implemented in #47)
// ============================================================================

export async function login(req: LoginRequest): Promise<LoginResponse> {
  const data = await apiRequest<LoginResponse>('/api/auth/login', {
    method: 'POST',
    body: req,
    skipCsrf: true,
  });
  setCsrfToken(data.csrf_token);
  return data;
}

export async function logout(): Promise<void> {
  try {
    await apiRequest<void>('/api/auth/logout', { method: 'POST' });
  } finally {
    clearCsrfToken();
  }
}

export async function getCurrentUser(): Promise<User> {
  return apiRequest<User>('/api/users/me');
}

export async function refreshCsrfToken(): Promise<string> {
  return fetchCsrfToken();
}

// ============================================================================
// Student Families & Activities API (GET + POST implemented in #23 / #47)
// ============================================================================

export async function listStudentFamilies(limit = 100, offset = 0): Promise<PageResponse<StudentFamily>> {
  const qs = new URLSearchParams({ limit: String(limit), offset: String(offset) });
  return apiRequest<PageResponse<StudentFamily>>(`/api/student-families?${qs.toString()}`);
}

export async function listActivities(params: ActivityListParams = {}): Promise<PageResponse<Activity>> {
  const qs = new URLSearchParams();
  if (params.family_id) qs.set('family_id', params.family_id);
  if (params.from) qs.set('from', params.from);
  if (params.to) qs.set('to', params.to);
  if (params.limit !== undefined) qs.set('limit', String(params.limit));
  if (params.offset !== undefined) qs.set('offset', String(params.offset));
  const query = qs.toString();
  return apiRequest<PageResponse<Activity>>(query ? `/api/activities?${query}` : '/api/activities');
}

export async function getActivity(activityId: string): Promise<Activity> {
  return apiRequest<Activity>(`/api/activities/${encodeURIComponent(activityId)}`);
}

export async function createActivity(req: CreateActivityRequest): Promise<Activity> {
  return apiRequest<Activity>('/api/activities', {
    method: 'POST',
    body: req,
  });
}

// ============================================================================
// Organizer Edit & Archive API — TODO (#48): backend endpoint not merged yet
// ============================================================================

/**
 * TODO (#48): Wire to merged PATCH /api/activities/{activityId} once #48 lands.
 */
export async function updateActivity(activityId: string, req: UpdateActivityRequest): Promise<Activity> {
  return apiRequest<Activity>(`/api/activities/${encodeURIComponent(activityId)}`, {
    method: 'PATCH',
    body: req,
  });
}

// ============================================================================
// Student Registration API — TODO (#49): backend endpoints not merged yet
// ============================================================================

/**
 * TODO (#49): Wire to merged POST /api/activities/{activityId}/registrations once #49 lands.
 */
export async function registerForActivity(activityId: string): Promise<RegistrationResponse> {
  return apiRequest<RegistrationResponse>(
    `/api/activities/${encodeURIComponent(activityId)}/registrations`,
    { method: 'POST', body: {} },
  );
}

/**
 * TODO (#49): Wire to merged GET /api/users/me/registrations once #49 lands.
 */
export async function listMyRegistrations(): Promise<PageResponse<StudentRegistrationItem> | StudentRegistrationItem[]> {
  return apiRequest<PageResponse<StudentRegistrationItem> | StudentRegistrationItem[]>(
    '/api/users/me/registrations',
  );
}

/**
 * TODO (#49): Wire to merged DELETE /api/registrations/{registrationId} once #49 lands.
 */
export async function cancelRegistration(registrationId: string): Promise<void> {
  await apiRequest<void>(`/api/registrations/${encodeURIComponent(registrationId)}`, {
    method: 'DELETE',
  });
}

// ============================================================================
// S3 Presigned POST Attachments & CV API — TODO (#50): backend not merged yet
// ============================================================================

/**
 * TODO (#50): Wire to merged GET /api/activities/{activityId}/attachments once #50 lands.
 */
export async function listActivityAttachments(
  activityId: string,
): Promise<PageResponse<AttachmentItem> | AttachmentItem[]> {
  return apiRequest<PageResponse<AttachmentItem> | AttachmentItem[]>(
    `/api/activities/${encodeURIComponent(activityId)}/attachments`,
  );
}

/**
 * TODO (#50): Wire to merged POST /api/activities/{activityId}/attachments/upload-url once #50 lands.
 */
export async function requestActivityAttachmentUploadUrl(
  activityId: string,
  req: AttachmentUploadUrlRequest,
): Promise<PresignedPostResponse> {
  return apiRequest<PresignedPostResponse>(
    `/api/activities/${encodeURIComponent(activityId)}/attachments/upload-url`,
    { method: 'POST', body: req },
  );
}

/**
 * TODO (#50): Wire to merged POST /api/activities/{activityId}/attachments/{attachmentId}/confirm once #50 lands.
 */
export async function confirmActivityAttachmentUpload(
  activityId: string,
  attachmentId: string,
): Promise<AttachmentItem> {
  return apiRequest<AttachmentItem>(
    `/api/activities/${encodeURIComponent(activityId)}/attachments/${encodeURIComponent(attachmentId)}/confirm`,
    { method: 'POST', body: {} },
  );
}

/**
 * TODO (#50): Wire to merged GET /api/activities/{activityId}/attachments/{attachmentId}/download-url once #50 lands.
 */
export async function getActivityAttachmentDownloadUrl(
  activityId: string,
  attachmentId: string,
): Promise<DownloadUrlResponse> {
  return apiRequest<DownloadUrlResponse>(
    `/api/activities/${encodeURIComponent(activityId)}/attachments/${encodeURIComponent(attachmentId)}/download-url`,
  );
}

/**
 * TODO (#50): Wire to merged POST /api/users/me/cv/upload-url once #50 lands.
 */
export async function requestCvUploadUrl(req: CvUploadUrlRequest): Promise<PresignedPostResponse> {
  return apiRequest<PresignedPostResponse>('/api/users/me/cv/upload-url', {
    method: 'POST',
    body: req,
  });
}

/**
 * TODO (#50): Wire to merged POST /api/users/me/cv/{attachmentId}/confirm once #50 lands.
 */
export async function confirmCvUpload(attachmentId: string): Promise<AttachmentItem> {
  return apiRequest<AttachmentItem>(
    `/api/users/me/cv/${encodeURIComponent(attachmentId)}/confirm`,
    { method: 'POST', body: {} },
  );
}

/**
 * TODO (#50): Wire to merged GET /api/users/me/cv/download-url once #50 lands.
 */
export async function getMyCvDownloadUrl(): Promise<DownloadUrlResponse> {
  return apiRequest<DownloadUrlResponse>('/api/users/me/cv/download-url');
}

// ============================================================================
// Roster Export API — TODO (#51): backend endpoint not merged yet
// ============================================================================

/**
 * TODO (#51): Wire to merged POST /api/activities/{activityId}/roster-exports once #51 lands.
 */
export async function exportActivityRoster(activityId: string): Promise<RosterExportResponse> {
  return apiRequest<RosterExportResponse>(
    `/api/activities/${encodeURIComponent(activityId)}/roster-exports`,
    { method: 'POST', body: {} },
  );
}

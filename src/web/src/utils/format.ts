import { ApiError } from '../api/client';

export function formatDateTime(iso: string): string {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return iso;
  return new Intl.DateTimeFormat(undefined, {
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(date);
}

export function toDateTimeLocalValue(iso: string): string {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '';
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

export function formatCategory(category: string): string {
  return category
    .split('_')
    .map((part) => (part ? part[0].toUpperCase() + part.slice(1) : ''))
    .join(' ');
}

export function formatRole(role: string): string {
  if (!role) return '';
  return role[0].toUpperCase() + role.slice(1);
}

export function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

const ERROR_CODE_TITLES: Record<string, string> = {
  ACTIVITY_FULL: 'Activity is full',
  DUPLICATE_REGISTRATION: 'Already registered',
  CAPACITY_BELOW_REGISTRATIONS: 'Capacity too low',
  ACTIVITY_ARCHIVED: 'Activity is archived',
  NOT_FAMILY_ORGANIZER: 'Not the family organizer (403)',
  REGISTRATION_NOT_OWNED: 'Registration not owned (403)',
  FILE_TOO_LARGE: 'File too large (413)',
  UNSUPPORTED_MEDIA_TYPE: 'Unsupported file type (415)',
  UPLOAD_NOT_FOUND: 'Upload not found in S3',
  SIZE_MISMATCH: 'Uploaded file size mismatch',
  VERSION_ID_MISSING: 'S3 versioning missing',
  ALREADY_CONFIRMED: 'Upload already confirmed',
  S3_UPLOAD_FAILED: 'Direct S3 upload failed',
  NOT_FOUND: 'Not found (404)',
  ACCOUNT_LOCKED: 'Account temporarily locked',
  RATE_LIMITED: 'Too many requests',
  INVALID_CREDENTIALS: 'Invalid email or password',
  VALIDATION_ERROR: 'Please check the form',
  FORBIDDEN: 'Access denied (403)',
  UNAUTHENTICATED: 'Sign in required (401)',
};

export function formatApiError(err: unknown): {
  title?: string;
  message: string;
  details: string[];
  code?: string;
  status?: number;
} {
  if (err instanceof ApiError) {
    const details = err.details?.map((d) => `${d.field}: ${d.message}`) ?? [];
    const title = ERROR_CODE_TITLES[err.code];
    return {
      title,
      code: err.code,
      status: err.status,
      message: `${err.message} (${err.code})`,
      details,
    };
  }
  if (err instanceof Error) {
    return { message: err.message, details: [] };
  }
  return { message: 'An unexpected error occurred.', details: [] };
}

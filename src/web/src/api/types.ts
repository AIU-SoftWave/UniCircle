/**
 * TypeScript contracts aligned with docs/02-srs/SRS.md §4–§5 and
 * src/api/UniCircle.Api (JsonNamingPolicy.SnakeCaseLower).
 */

export type UserRole = 'student' | 'organizer' | 'admin';

export interface User {
  id: string;
  email: string;
  role: UserRole;
  created_at: string;
}

export interface LoginRequest {
  email: string;
  password: string;
}

export interface LoginResponse {
  user: User;
  csrf_token: string;
}

export interface CsrfResponse {
  csrf_token: string;
}

export interface FieldError {
  field: string;
  message: string;
}

export interface ApiErrorBody {
  code: string;
  message: string;
  details?: FieldError[];
}

export interface ErrorEnvelope {
  error: ApiErrorBody;
}

export interface PageResponse<T> {
  items: T[];
  limit: number;
  offset: number;
  total: number;
}

export type FamilyCategory =
  | 'sports'
  | 'job_fair'
  | 'hackathon'
  | 'technical_club'
  | 'cultural_club';

export interface StudentFamily {
  id: string;
  organizer_id: string;
  name: string;
  category: FamilyCategory | string;
}

export type ActivityStatus = 'draft' | 'published' | 'archived';

export interface Activity {
  id: string;
  student_family_id: string;
  title: string;
  starts_at: string;
  ends_at: string;
  venue: string;
  seat_capacity: number;
  registered_count: number;
  remaining_seats: number;
  status: ActivityStatus;
}

export interface ActivityListParams {
  family_id?: string;
  from?: string;
  to?: string;
  limit?: number;
  offset?: number;
}

export interface CreateActivityRequest {
  student_family_id: string;
  title: string;
  starts_at: string;
  ends_at: string;
  venue: string;
  seat_capacity: number;
}

export interface UpdateActivityRequest {
  title?: string;
  starts_at?: string;
  ends_at?: string;
  venue?: string;
  seat_capacity?: number;
  status?: 'published' | 'archived';
}

export type RegistrationStatus = 'registered' | 'cancelled';

export interface RegistrationResponse {
  registration_id: string;
  activity_id: string;
  status: RegistrationStatus;
}

export interface RegistrationResult {
  registration: RegistrationResponse;
  reactivated: boolean;
}

export interface RegistrationActivitySummary {
  id: string;
  student_family_id: string;
  title: string;
  starts_at: string;
  ends_at: string;
  venue: string;
  seat_capacity: number;
  status: ActivityStatus;
}

export interface StudentRegistrationItem {
  registration_id: string;
  status: RegistrationStatus;
  registered_at: string;
  cancelled_at?: string | null;
  activity: RegistrationActivitySummary;
}

// TODO (#50): confirm exact S3 attachment / CV payloads once #50 merges.
export type ActivityAttachmentKind = 'poster' | 'rulebook';

export interface AttachmentUploadUrlRequest {
  kind: ActivityAttachmentKind;
  file_name: string;
  content_type: string;
  size_bytes: number;
}

export interface CvUploadUrlRequest {
  file_name: string;
  content_type: string;
  size_bytes: number;
  registration_id?: string;
}

export interface PresignedPostResponse {
  attachment_id: string;
  object_key: string;
  upload_url: string;
  fields: Record<string, string>;
  expires_at: string;
}

export interface AttachmentItem {
  id: string;
  activity_id?: string | null;
  registration_id?: string | null;
  file_type: 'poster' | 'rulebook' | 'cv' | 'roster' | string;
  original_filename: string;
  content_type: string;
  size_bytes: number;
  s3_version_id?: string | null;
  upload_status: 'pending' | 'confirmed' | string;
  created_at: string;
  confirmed_at?: string | null;
}

export interface DownloadUrlResponse {
  download_url: string;
  expires_at: string;
}

// TODO (#51): confirm exact roster export response once #51 merges.
export interface RosterExportResponse {
  attachment_id?: string;
  object_key?: string;
  download_url: string;
  expires_at: string;
  row_count?: number;
}

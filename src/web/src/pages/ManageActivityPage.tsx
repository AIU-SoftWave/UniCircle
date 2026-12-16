import { useCallback, useEffect, useState, type FormEvent } from 'react';
import {
  confirmActivityAttachmentUpload,
  exportActivityRoster,
  getActivity,
  getActivityAttachmentDownloadUrl,
  listActivityAttachments,
  listStudentFamilies,
  requestActivityAttachmentUploadUrl,
  updateActivity,
  uploadToPresignedPost,
} from '../api/client';
import type {
  Activity,
  ActivityAttachmentKind,
  AttachmentSummary,
  RosterExportResponse,
  StudentFamily,
} from '../api/types';
import { useAuth } from '../auth/useAuth';
import { CapacityMeter, PageHeader, StatusAlert } from '../components/StatusAlert';
import { Link } from '../router';
import {
  formatApiError,
  formatBytes,
  formatDateTime,
  toDateTimeLocalValue,
} from '../utils/format';

const MAX_POSTER_BYTES = 5 * 1024 * 1024; // 5 MB per SRS §4.2
const MAX_RULEBOOK_BYTES = 10 * 1024 * 1024; // 10 MB per SRS §4.2

/**
 * Organizer Manage Activity page covering:
 * - Edit & Archive (#48: PATCH /api/activities/{activityId})
 * - Poster & Rulebook presigned-POST upload + confirm + download (#50)
 * - Attendee CSV Roster export (#51: POST /api/activities/{activityId}/roster-exports)
 */
export function ManageActivityPage({ activityId }: { activityId: string }) {
  const { user } = useAuth();
  const [activity, setActivity] = useState<Activity | null>(null);
  const [family, setFamily] = useState<StudentFamily | null>(null);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState<string | null>(null);

  // Edit form state (wired to #48 PATCH /api/activities/{id})
  const [title, setTitle] = useState('');
  const [startsAt, setStartsAt] = useState('');
  const [endsAt, setEndsAt] = useState('');
  const [venue, setVenue] = useState('');
  const [seatCapacity, setSeatCapacity] = useState('');
  const [editBusy, setEditBusy] = useState(false);
  const [editNotice, setEditNotice] = useState<{
    kind: 'success' | 'error';
    title?: string;
    message: string;
    details?: string[];
  } | null>(null);

  // Attachment upload & listing state (wired to #50)
  const [attachments, setAttachments] = useState<AttachmentSummary[]>([]);
  const [attachmentsLoading, setAttachmentsLoading] = useState(true);
  const [uploadKind, setUploadKind] = useState<ActivityAttachmentKind>('poster');
  const [uploadFile, setUploadFile] = useState<File | null>(null);
  const [uploadInputKey, setUploadInputKey] = useState(0);
  const [uploadBusy, setUploadBusy] = useState(false);
  const [downloadingId, setDownloadingId] = useState<string | null>(null);
  const [uploadNotice, setUploadNotice] = useState<{
    kind: 'success' | 'error';
    title?: string;
    message: string;
    details?: string[];
  } | null>(null);

  // Roster export state (wired to #51)
  const [rosterBusy, setRosterBusy] = useState(false);
  const [rosterResult, setRosterResult] = useState<RosterExportResponse | null>(null);
  const [rosterNotice, setRosterNotice] = useState<{
    kind: 'success' | 'error';
    title?: string;
    message: string;
    details?: string[];
  } | null>(null);

  const loadActivity = useCallback(async () => {
    setLoading(true);
    setLoadError(null);
    try {
      const [act, famPage] = await Promise.all([
        getActivity(activityId),
        listStudentFamilies(100, 0).catch(() => null),
      ]);
      setActivity(act);
      setFamily(famPage?.items.find((f) => f.id === act.student_family_id) ?? null);
      setTitle(act.title);
      setStartsAt(toDateTimeLocalValue(act.starts_at));
      setEndsAt(toDateTimeLocalValue(act.ends_at));
      setVenue(act.venue);
      setSeatCapacity(String(act.seat_capacity));
    } catch (err) {
      setLoadError(formatApiError(err).message);
    } finally {
      setLoading(false);
    }
  }, [activityId]);

  const loadAttachments = useCallback(async () => {
    setAttachmentsLoading(true);
    try {
      const res = await listActivityAttachments(activityId);
      setAttachments(res.items);
    } catch (err) {
      const formatted = formatApiError(err);
      setUploadNotice({
        kind: 'error',
        title: formatted.title,
        message: formatted.message,
      });
    } finally {
      setAttachmentsLoading(false);
    }
  }, [activityId]);

  useEffect(() => {
    void loadActivity();
    void loadAttachments();
  }, [loadActivity, loadAttachments]);

  async function handleSaveEdit(e: FormEvent) {
    e.preventDefault();
    setEditBusy(true);
    setEditNotice(null);
    try {
      const updated = await updateActivity(activityId, {
        title: title.trim(),
        starts_at: new Date(startsAt).toISOString(),
        ends_at: new Date(endsAt).toISOString(),
        venue: venue.trim(),
        seat_capacity: Number.parseInt(seatCapacity, 10),
      });
      setActivity(updated);
      setEditNotice({ kind: 'success', title: 'Saved', message: 'Activity updated.' });
    } catch (err) {
      const formatted = formatApiError(err);
      setEditNotice({
        kind: 'error',
        title: formatted.title,
        message: formatted.message,
        details: formatted.details,
      });
    } finally {
      setEditBusy(false);
    }
  }

  async function handleArchive() {
    setEditBusy(true);
    setEditNotice(null);
    try {
      const updated = await updateActivity(activityId, { status: 'archived' });
      setActivity(updated);
      setEditNotice({
        kind: 'success',
        title: 'Activity archived',
        message: 'This activity is now archived and hidden from student discovery.',
      });
    } catch (err) {
      const formatted = formatApiError(err);
      setEditNotice({
        kind: 'error',
        title: formatted.title,
        message: formatted.message,
        details: formatted.details,
      });
    } finally {
      setEditBusy(false);
    }
  }

  async function handleUploadAttachment(e: FormEvent) {
    e.preventDefault();
    setUploadNotice(null);

    if (!uploadFile) {
      setUploadNotice({ kind: 'error', title: 'No file selected', message: 'Select a file to upload.' });
      return;
    }
    if (uploadFile.size <= 0) {
      setUploadNotice({
        kind: 'error',
        title: 'Empty file',
        message: 'The selected file is empty (0 bytes).',
      });
      return;
    }
    if (uploadKind === 'poster') {
      if (uploadFile.type !== 'image/png' && uploadFile.type !== 'image/jpeg') {
        setUploadNotice({
          kind: 'error',
          title: 'Unsupported file type (415)',
          message: 'Posters must be PNG or JPEG images (image/png, image/jpeg).',
        });
        return;
      }
      if (uploadFile.size > MAX_POSTER_BYTES) {
        setUploadNotice({
          kind: 'error',
          title: 'File too large (413)',
          message: 'Posters must be 5 MB or smaller (SRS §4.2).',
        });
        return;
      }
    } else {
      if (uploadFile.type !== 'application/pdf') {
        setUploadNotice({
          kind: 'error',
          title: 'Unsupported file type (415)',
          message: 'Rulebooks must be PDF files (application/pdf).',
        });
        return;
      }
      if (uploadFile.size > MAX_RULEBOOK_BYTES) {
        setUploadNotice({
          kind: 'error',
          title: 'File too large (413)',
          message: 'Rulebooks must be 10 MB or smaller (SRS §4.2).',
        });
        return;
      }
    }

    setUploadBusy(true);
    try {
      const presigned = await requestActivityAttachmentUploadUrl(activityId, {
        kind: uploadKind,
        content_type: uploadFile.type,
        size_bytes: uploadFile.size,
        file_name: uploadFile.name,
      });
      await uploadToPresignedPost(presigned.upload_url, presigned.fields, uploadFile);
      const confirmed = await confirmActivityAttachmentUpload(activityId, presigned.attachment_id);
      setUploadFile(null);
      setUploadInputKey((k) => k + 1);
      setUploadNotice({
        kind: 'success',
        title: `${confirmed.kind} uploaded`,
        message: `Confirmed ${uploadFile.name} (${formatBytes(confirmed.size_bytes)}, S3 version ${confirmed.s3_version_id.slice(0, 12)}).`,
      });
      await loadAttachments();
    } catch (err) {
      const formatted = formatApiError(err);
      setUploadNotice({
        kind: 'error',
        title: formatted.title,
        message: formatted.message,
        details: formatted.details,
      });
    } finally {
      setUploadBusy(false);
    }
  }

  async function handleDownloadAttachment(att: AttachmentSummary) {
    setDownloadingId(att.attachment_id);
    setUploadNotice(null);
    try {
      const res = await getActivityAttachmentDownloadUrl(activityId, att.attachment_id);
      window.open(res.download_url, '_blank', 'noopener,noreferrer');
    } catch (err) {
      const formatted = formatApiError(err);
      setUploadNotice({ kind: 'error', title: formatted.title, message: formatted.message });
    } finally {
      setDownloadingId(null);
    }
  }

  async function handleExportRoster() {
    setRosterBusy(true);
    setRosterNotice(null);
    try {
      const res = await exportActivityRoster(activityId);
      setRosterResult(res);
      setRosterNotice({
        kind: 'success',
        title: 'Roster CSV ready',
        message: `Generated CSV with ${res.row_count} registered attendee${res.row_count === 1 ? '' : 's'} (export ID: ${res.export_id}).`,
      });
      window.open(res.download_url, '_blank', 'noopener,noreferrer');
    } catch (err) {
      const formatted = formatApiError(err);
      setRosterNotice({
        kind: 'error',
        title: formatted.title,
        message: formatted.message,
        details: formatted.details,
      });
    } finally {
      setRosterBusy(false);
    }
  }

  if (loading) return <p className="muted">Loading activity…</p>;
  if (loadError) {
    return (
      <div className="stack">
        <Link to="/organizer" className="back-link">
          ← Back to Organizer Studio
        </Link>
        <StatusAlert kind="error" message={loadError} />
      </div>
    );
  }
  if (!activity) return null;

  const isForeignOrganizer =
    user?.role === 'organizer' && family !== null && family.organizer_id !== user.id;

  return (
    <div className="stack-lg">
      <Link to="/organizer" className="back-link">
        ← Back to Organizer Studio
      </Link>

      <PageHeader
        title={`Manage: ${activity.title}`}
        subtitle={`${family ? `${family.name} · ` : ''}Status: ${activity.status} · ID: ${activity.id}`}
        actions={
          <Link to={`/activities/${activity.id}`} className="btn btn-secondary">
            Public View
          </Link>
        }
      />

      {isForeignOrganizer && (
        <StatusAlert
          kind="info"
          title="Different family organizer"
          message="This activity belongs to a student family led by another organizer. Attempting to save, archive, or upload attachments will be rejected by the API with NOT_FAMILY_ORGANIZER (403)."
        />
      )}

      <section className="card stack">
        <h2>Capacity Snapshot</h2>
        <CapacityMeter
          registered={activity.registered_count}
          capacity={activity.seat_capacity}
          remainingSeats={activity.remaining_seats}
        />
      </section>

      <section className="card stack">
        <h2>Edit or Archive Activity</h2>
        {activity.status === 'archived' && (
          <StatusAlert
            kind="info"
            title="Archived activity"
            message="Archived activities are hidden from students and cannot be re-published (ACTIVITY_ARCHIVED)."
          />
        )}
        {editNotice && (
          <StatusAlert
            kind={editNotice.kind}
            title={editNotice.title}
            message={editNotice.message}
            details={editNotice.details}
          />
        )}

        <form onSubmit={handleSaveEdit} className="stack">
          <label className="field">
            <span>Title</span>
            <input type="text" required value={title} onChange={(e) => setTitle(e.target.value)} />
          </label>

          <div className="grid-2">
            <label className="field">
              <span>Starts At</span>
              <input
                type="datetime-local"
                required
                value={startsAt}
                onChange={(e) => setStartsAt(e.target.value)}
              />
            </label>
            <label className="field">
              <span>Ends At</span>
              <input
                type="datetime-local"
                required
                value={endsAt}
                onChange={(e) => setEndsAt(e.target.value)}
              />
            </label>
          </div>

          <div className="grid-2">
            <label className="field">
              <span>Venue</span>
              <input type="text" required value={venue} onChange={(e) => setVenue(e.target.value)} />
            </label>
            <label className="field">
              <span>Seat Capacity</span>
              <input
                type="number"
                required
                min={1}
                max={10000}
                value={seatCapacity}
                onChange={(e) => setSeatCapacity(e.target.value)}
              />
            </label>
          </div>

          <div className="button-row">
            <button type="submit" className="btn btn-primary" disabled={editBusy}>
              {editBusy ? 'Saving…' : 'Save Changes'}
            </button>
            <button
              type="button"
              className="btn btn-danger"
              disabled={editBusy || activity.status === 'archived'}
              onClick={handleArchive}
            >
              {activity.status === 'archived' ? 'Archived' : 'Archive Activity'}
            </button>
          </div>
        </form>
      </section>

      <section className="card stack">
        <h2>Versioned Poster &amp; Rulebook Upload</h2>
        <p className="muted small">
          Files upload directly to private Amazon S3 via short-lived presigned POST and are
          confirmed with <code>HeadObject</code>. Re-uploading creates a new S3 version on the
          stable key.
        </p>
        {uploadNotice && (
          <StatusAlert
            kind={uploadNotice.kind}
            title={uploadNotice.title}
            message={uploadNotice.message}
            details={uploadNotice.details}
          />
        )}

        <form onSubmit={handleUploadAttachment} className="stack">
          <div className="grid-2">
            <label className="field">
              <span>Attachment Type</span>
              <select
                value={uploadKind}
                onChange={(e) => {
                  setUploadKind(e.target.value as ActivityAttachmentKind);
                  setUploadFile(null);
                  setUploadInputKey((k) => k + 1);
                }}
              >
                <option value="poster">Poster (PNG/JPEG, max 5 MB)</option>
                <option value="rulebook">Rulebook (PDF, max 10 MB)</option>
              </select>
            </label>

            <label className="field">
              <span>File</span>
              <input
                key={uploadInputKey}
                type="file"
                accept={uploadKind === 'poster' ? 'image/png,image/jpeg' : 'application/pdf,.pdf'}
                onChange={(e) => setUploadFile(e.target.files?.[0] ?? null)}
              />
            </label>
          </div>

          <div>
            <button type="submit" className="btn btn-primary" disabled={uploadBusy}>
              {uploadBusy ? 'Uploading to S3…' : `Upload ${uploadKind}`}
            </button>
          </div>
        </form>

        {attachmentsLoading ? (
          <p className="muted small">Loading confirmed attachments…</p>
        ) : attachments.length === 0 ? (
          <p className="muted small">No confirmed posters or rulebooks yet.</p>
        ) : (
          <ul className="item-list">
            {attachments.map((att) => (
              <li key={att.attachment_id} className="item-row">
                <div>
                  <strong>{att.file_name || att.kind}</strong>
                  <div className="muted small">
                    {att.kind} · {att.content_type} · {formatBytes(att.size_bytes)} · version{' '}
                    <code>{att.s3_version_id.slice(0, 12)}</code> · confirmed{' '}
                    {formatDateTime(att.confirmed_at)}
                  </div>
                </div>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  disabled={downloadingId === att.attachment_id}
                  onClick={() => handleDownloadAttachment(att)}
                >
                  {downloadingId === att.attachment_id ? 'Preparing link…' : 'Download'}
                </button>
              </li>
            ))}
          </ul>
        )}
      </section>

      <section className="card stack">
        <h2>Attendee Roster Export (CSV)</h2>
        <p className="muted small">
          Generates a CSV of currently registered attendees in private Amazon S3 and opens a
          short-lived presigned download URL.
        </p>
        {rosterNotice && (
          <StatusAlert
            kind={rosterNotice.kind}
            title={rosterNotice.title}
            message={rosterNotice.message}
            details={rosterNotice.details}
          />
        )}

        <div className="button-row">
          <button
            type="button"
            className="btn btn-primary"
            onClick={handleExportRoster}
            disabled={rosterBusy}
          >
            {rosterBusy ? 'Generating CSV…' : 'Export roster (CSV)'}
          </button>
          {rosterResult && (
            <a
              href={rosterResult.download_url}
              target="_blank"
              rel="noopener noreferrer"
              className="btn btn-secondary"
            >
              Download CSV ({rosterResult.row_count} rows · expires{' '}
              {formatDateTime(rosterResult.expires_at)})
            </a>
          )}
        </div>
      </section>
    </div>
  );
}

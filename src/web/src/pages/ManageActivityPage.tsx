import { useCallback, useEffect, useState, type FormEvent } from 'react';
import {
  confirmActivityAttachmentUpload,
  exportActivityRoster,
  getActivity,
  getActivityAttachmentDownloadUrl,
  isEndpointUnavailable,
  listActivityAttachments,
  listStudentFamilies,
  requestActivityAttachmentUploadUrl,
  updateActivity,
  uploadToPresignedPost,
} from '../api/client';
import type {
  Activity,
  ActivityAttachmentKind,
  AttachmentItem,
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
 * - Poster & Rulebook presigned-POST upload + confirm (TODO #50)
 * - Attendee CSV Roster export (TODO #51: POST /api/activities/{activityId}/roster-exports)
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

  // Attachment upload state (TODO #50)
  const [attachments, setAttachments] = useState<AttachmentItem[]>([]);
  const [attachmentsTodo, setAttachmentsTodo] = useState(false);
  const [uploadKind, setUploadKind] = useState<ActivityAttachmentKind>('poster');
  const [uploadFile, setUploadFile] = useState<File | null>(null);
  const [uploadBusy, setUploadBusy] = useState(false);
  const [uploadNotice, setUploadNotice] = useState<{
    kind: 'success' | 'error' | 'todo';
    message: string;
  } | null>(null);

  // Roster export state (TODO #51)
  const [rosterBusy, setRosterBusy] = useState(false);
  const [rosterResult, setRosterResult] = useState<RosterExportResponse | null>(null);
  const [rosterNotice, setRosterNotice] = useState<{
    kind: 'success' | 'error' | 'todo';
    message: string;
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
    try {
      const res = await listActivityAttachments(activityId);
      setAttachments(Array.isArray(res) ? res : res.items);
      setAttachmentsTodo(false);
    } catch (err) {
      if (isEndpointUnavailable(err)) {
        setAttachmentsTodo(true);
      }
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
      setUploadNotice({ kind: 'error', message: 'Select a file to upload.' });
      return;
    }
    if (uploadKind === 'poster') {
      if (uploadFile.type !== 'image/png' && uploadFile.type !== 'image/jpeg') {
        setUploadNotice({ kind: 'error', message: 'Posters must be PNG or JPEG images.' });
        return;
      }
      if (uploadFile.size > MAX_POSTER_BYTES) {
        setUploadNotice({ kind: 'error', message: 'Posters must be 5 MB or smaller (SRS §4.2).' });
        return;
      }
    } else {
      if (uploadFile.type !== 'application/pdf') {
        setUploadNotice({ kind: 'error', message: 'Rulebooks must be PDF files.' });
        return;
      }
      if (uploadFile.size > MAX_RULEBOOK_BYTES) {
        setUploadNotice({ kind: 'error', message: 'Rulebooks must be 10 MB or smaller (SRS §4.2).' });
        return;
      }
    }

    setUploadBusy(true);
    try {
      const presigned = await requestActivityAttachmentUploadUrl(activityId, {
        kind: uploadKind,
        file_name: uploadFile.name,
        content_type: uploadFile.type,
        size_bytes: uploadFile.size,
      });
      await uploadToPresignedPost(presigned.upload_url, presigned.fields, uploadFile);
      const confirmed = await confirmActivityAttachmentUpload(activityId, presigned.attachment_id);
      setUploadFile(null);
      setUploadNotice({
        kind: 'success',
        message: `Uploaded ${confirmed.file_type}: ${confirmed.original_filename}.`,
      });
      await loadAttachments();
    } catch (err) {
      if (isEndpointUnavailable(err)) {
        setUploadNotice({
          kind: 'todo',
          message:
            'TODO (#50): /api/activities/{activityId}/attachments/* endpoints are not merged on the backend yet.',
        });
      } else {
        setUploadNotice({ kind: 'error', message: formatApiError(err).message });
      }
    } finally {
      setUploadBusy(false);
    }
  }

  async function handleDownloadAttachment(att: AttachmentItem) {
    setUploadNotice(null);
    try {
      const res = await getActivityAttachmentDownloadUrl(activityId, att.id);
      window.open(res.download_url, '_blank', 'noopener,noreferrer');
    } catch (err) {
      setUploadNotice({ kind: 'error', message: formatApiError(err).message });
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
        message: 'Roster CSV generated in private S3. Use the short-lived link below to download.',
      });
    } catch (err) {
      if (isEndpointUnavailable(err)) {
        setRosterNotice({
          kind: 'todo',
          message:
            'TODO (#51): POST /api/activities/{activityId}/roster-exports is not merged on the backend yet.',
        });
      } else {
        setRosterNotice({ kind: 'error', message: formatApiError(err).message });
      }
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
          message="This activity belongs to a student family led by another organizer. Attempting to save or archive will be rejected by the API with NOT_FAMILY_ORGANIZER (403)."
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
        <StatusAlert
          kind="todo"
          title="Phase 2 backend integration (#50)"
          message="Wired to presigned POST + confirm endpoints; re-uploading overwrites the stable S3 key to create a new version."
        />
        {uploadNotice && <StatusAlert kind={uploadNotice.kind} message={uploadNotice.message} />}

        <form onSubmit={handleUploadAttachment} className="stack">
          <div className="grid-2">
            <label className="field">
              <span>Attachment Type</span>
              <select
                value={uploadKind}
                onChange={(e) => setUploadKind(e.target.value as ActivityAttachmentKind)}
              >
                <option value="poster">Poster (PNG/JPEG, max 5 MB)</option>
                <option value="rulebook">Rulebook (PDF, max 10 MB)</option>
              </select>
            </label>

            <label className="field">
              <span>File</span>
              <input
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

        {!attachmentsTodo && attachments.length > 0 && (
          <ul className="item-list">
            {attachments.map((att) => (
              <li key={att.id} className="item-row">
                <div>
                  <strong>{att.original_filename}</strong>
                  <div className="muted small">
                    {att.file_type} · {formatBytes(att.size_bytes)}
                    {att.s3_version_id ? ` · version ${att.s3_version_id.slice(0, 10)}` : ''}
                  </div>
                </div>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  onClick={() => handleDownloadAttachment(att)}
                >
                  Download
                </button>
              </li>
            ))}
          </ul>
        )}
      </section>

      <section className="card stack">
        <h2>Attendee Roster Export (CSV)</h2>
        <StatusAlert
          kind="todo"
          title="Phase 2 backend integration (#51)"
          message="Wired to POST /api/activities/{activityId}/roster-exports to generate a private S3 CSV and return a short-lived download URL."
        />
        {rosterNotice && <StatusAlert kind={rosterNotice.kind} message={rosterNotice.message} />}

        <div className="button-row">
          <button
            type="button"
            className="btn btn-primary"
            onClick={handleExportRoster}
            disabled={rosterBusy}
          >
            {rosterBusy ? 'Generating CSV…' : 'Export Attendee Roster CSV'}
          </button>
          {rosterResult && (
            <a
              href={rosterResult.download_url}
              target="_blank"
              rel="noopener noreferrer"
              className="btn btn-secondary"
            >
              Download Roster CSV (expires {formatDateTime(rosterResult.expires_at)})
            </a>
          )}
        </div>
      </section>
    </div>
  );
}

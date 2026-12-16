import { useCallback, useEffect, useState } from 'react';
import {
  cancelRegistration,
  getActivity,
  getActivityAttachmentDownloadUrl,
  isEndpointUnavailable,
  listActivityAttachments,
  listMyRegistrations,
  listStudentFamilies,
  registerForActivity,
} from '../api/client';
import type { Activity, AttachmentItem, RegistrationResponse, StudentFamily } from '../api/types';
import { useAuth } from '../auth/useAuth';
import { CapacityMeter, PageHeader, StatusAlert } from '../components/StatusAlert';
import { Link } from '../router';
import { formatApiError, formatBytes, formatCategory, formatDateTime } from '../utils/format';

export function ActivityDetailPage({ activityId }: { activityId: string }) {
  const { user } = useAuth();
  const [activity, setActivity] = useState<Activity | null>(null);
  const [family, setFamily] = useState<StudentFamily | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<{ title?: string; message: string; details: string[] } | null>(
    null,
  );

  // Student registration state (wired to #49 endpoints)
  const [registration, setRegistration] = useState<RegistrationResponse | null>(null);
  const [regBusy, setRegBusy] = useState(false);
  const [regNotice, setRegNotice] = useState<{
    kind: 'success' | 'error';
    title?: string;
    message: string;
  } | null>(null);

  // Confirmed attachments state (TODO #50 backend)
  const [attachments, setAttachments] = useState<AttachmentItem[]>([]);
  const [attachmentsTodo, setAttachmentsTodo] = useState(false);
  const [attachmentError, setAttachmentError] = useState<string | null>(null);

  const isStudent = user?.role === 'student';
  const isOrganizerOrAdmin = user?.role === 'organizer' || user?.role === 'admin';

  const loadDetail = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [act, famPage] = await Promise.all([
        getActivity(activityId),
        listStudentFamilies(100, 0).catch(() => null),
      ]);
      setActivity(act);
      setFamily(famPage?.items.find((f) => f.id === act.student_family_id) ?? null);
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setLoading(false);
    }
  }, [activityId]);

  const loadStudentRegistration = useCallback(async () => {
    if (!isStudent) return;
    try {
      const page = await listMyRegistrations(100, 0);
      const match = page.items.find((item) => item.activity.id === activityId);
      if (match) {
        setRegistration({
          registration_id: match.registration_id,
          activity_id: match.activity.id,
          status: match.status,
        });
      } else {
        setRegistration(null);
      }
    } catch {
      // Non-fatal: student can still invoke register directly.
    }
  }, [activityId, isStudent]);

  const loadAttachments = useCallback(async () => {
    setAttachmentError(null);
    try {
      const res = await listActivityAttachments(activityId);
      setAttachments(Array.isArray(res) ? res : res.items);
      setAttachmentsTodo(false);
    } catch (err) {
      if (isEndpointUnavailable(err)) {
        setAttachmentsTodo(true);
      } else {
        setAttachmentError(formatApiError(err).message);
      }
    }
  }, [activityId]);

  useEffect(() => {
    void loadDetail();
    void loadStudentRegistration();
    void loadAttachments();
  }, [loadDetail, loadStudentRegistration, loadAttachments]);

  async function handleRegister() {
    setRegBusy(true);
    setRegNotice(null);
    try {
      const { registration: reg, reactivated } = await registerForActivity(activityId);
      setRegistration(reg);
      setRegNotice({
        kind: 'success',
        title: reactivated ? 'Registration reactivated' : 'Registered',
        message: reactivated
          ? `Your previous registration was reactivated (ID: ${reg.registration_id}).`
          : `You are registered for this activity (ID: ${reg.registration_id}).`,
      });
      await loadDetail();
    } catch (err) {
      const formatted = formatApiError(err);
      setRegNotice({
        kind: 'error',
        title: formatted.title,
        message: formatted.message,
      });
      if (formatted.code === 'DUPLICATE_REGISTRATION' || formatted.code === 'ACTIVITY_FULL') {
        await Promise.all([loadDetail(), loadStudentRegistration()]);
      }
    } finally {
      setRegBusy(false);
    }
  }

  async function handleCancel() {
    if (!registration) return;
    setRegBusy(true);
    setRegNotice(null);
    try {
      await cancelRegistration(registration.registration_id);
      setRegistration({ ...registration, status: 'cancelled' });
      setRegNotice({
        kind: 'success',
        title: 'Registration cancelled',
        message: 'Your seat has been released. You can re-register later while seats remain.',
      });
      await loadDetail();
    } catch (err) {
      const formatted = formatApiError(err);
      setRegNotice({ kind: 'error', title: formatted.title, message: formatted.message });
    } finally {
      setRegBusy(false);
    }
  }

  async function handleDownloadAttachment(att: AttachmentItem) {
    setAttachmentError(null);
    try {
      const res = await getActivityAttachmentDownloadUrl(activityId, att.id);
      window.open(res.download_url, '_blank', 'noopener,noreferrer');
    } catch (err) {
      setAttachmentError(formatApiError(err).message);
    }
  }

  if (loading) return <p className="muted">Loading activity details…</p>;
  if (error) {
    return (
      <div className="stack">
        <Link to="/activities" className="back-link">
          ← Back to activities
        </Link>
        <StatusAlert
          kind="error"
          title={error.title}
          message={error.message}
          details={error.details}
        />
      </div>
    );
  }
  if (!activity) return null;

  const isFull = activity.remaining_seats === 0;
  const isRegistered = registration?.status === 'registered';
  const wasCancelled = registration?.status === 'cancelled';

  return (
    <div className="stack-lg">
      <Link to="/activities" className="back-link">
        ← Back to activities
      </Link>

      <PageHeader
        title={activity.title}
        subtitle={
          family
            ? `${family.name} · ${formatCategory(family.category)}`
            : `Family ID: ${activity.student_family_id}`
        }
        actions={
          isOrganizerOrAdmin ? (
            <Link to={`/organizer/activities/${activity.id}`} className="btn btn-primary">
              Manage Activity
            </Link>
          ) : undefined
        }
      />

      <section className="card stack">
        <div className="card-meta">
          <span
            className={`badge ${activity.status === 'archived' ? 'badge-danger' : 'badge-neutral'}`}
          >
            Status: {activity.status}
          </span>
          <span className="muted small">ID: {activity.id}</span>
        </div>

        <dl className="detail-list">
          <div>
            <dt>Starts</dt>
            <dd>{formatDateTime(activity.starts_at)}</dd>
          </div>
          <div>
            <dt>Ends</dt>
            <dd>{formatDateTime(activity.ends_at)}</dd>
          </div>
          <div>
            <dt>Venue</dt>
            <dd>{activity.venue}</dd>
          </div>
        </dl>

        <CapacityMeter
          registered={activity.registered_count}
          capacity={activity.seat_capacity}
          remainingSeats={activity.remaining_seats}
        />

        {isStudent && (
          <div className="action-box stack">
            <h3>Student Registration</h3>
            {regNotice && (
              <StatusAlert
                kind={regNotice.kind}
                title={regNotice.title}
                message={regNotice.message}
              />
            )}
            <div className="button-row">
              {!isRegistered ? (
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={handleRegister}
                  disabled={regBusy || isFull || activity.status !== 'published'}
                >
                  {regBusy
                    ? 'Working…'
                    : isFull
                      ? 'Activity Full'
                      : wasCancelled
                        ? 'Re-register for Activity'
                        : 'Register for Activity'}
                </button>
              ) : (
                <button
                  type="button"
                  className="btn btn-danger"
                  onClick={handleCancel}
                  disabled={regBusy}
                >
                  {regBusy ? 'Cancelling…' : 'Cancel Registration'}
                </button>
              )}
              <Link to="/registrations" className="btn btn-secondary">
                View My Registrations
              </Link>
            </div>
          </div>
        )}
      </section>

      <section className="card stack">
        <h2>Posters &amp; Rulebooks</h2>
        {attachmentsTodo ? (
          <StatusAlert
            kind="todo"
            title="Pending backend (#50)"
            message="GET /api/activities/{activityId}/attachments and presigned download URLs will activate once #50 merges."
          />
        ) : attachmentError ? (
          <StatusAlert kind="error" message={attachmentError} />
        ) : attachments.length === 0 ? (
          <p className="muted">No confirmed posters or rulebooks uploaded for this activity yet.</p>
        ) : (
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
    </div>
  );
}

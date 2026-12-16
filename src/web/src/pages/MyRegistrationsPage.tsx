import { useCallback, useEffect, useState } from 'react';
import { cancelRegistration, listMyRegistrations, registerForActivity } from '../api/client';
import type { StudentRegistrationItem } from '../api/types';
import { PageHeader, StatusAlert } from '../components/StatusAlert';
import { Link } from '../router';
import { formatApiError, formatDateTime } from '../utils/format';

const PAGE_SIZE = 20;

/**
 * Student "My Registrations" view (SRS §5, #49: GET /api/users/me/registrations,
 * DELETE /api/registrations/{registrationId}, POST /api/activities/{activityId}/registrations).
 */
export function MyRegistrationsPage() {
  const [items, setItems] = useState<StudentRegistrationItem[]>([]);
  const [total, setTotal] = useState(0);
  const [offset, setOffset] = useState(0);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<{ title?: string; message: string; details: string[] } | null>(
    null,
  );
  const [actionNotice, setActionNotice] = useState<{ title?: string; message: string } | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const page = await listMyRegistrations(PAGE_SIZE, offset);
      setItems(page.items);
      setTotal(page.total);
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setLoading(false);
    }
  }, [offset]);

  useEffect(() => {
    void load();
  }, [load]);

  async function handleCancel(registrationId: string) {
    setBusyId(registrationId);
    setError(null);
    setActionNotice(null);
    try {
      await cancelRegistration(registrationId);
      setActionNotice({
        title: 'Registration cancelled',
        message: 'Your seat has been released.',
      });
      await load();
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setBusyId(null);
    }
  }

  async function handleReRegister(item: StudentRegistrationItem) {
    setBusyId(item.registration_id);
    setError(null);
    setActionNotice(null);
    try {
      const { reactivated } = await registerForActivity(item.activity.id);
      setActionNotice({
        title: reactivated ? 'Registration reactivated' : 'Registered',
        message: `You are registered again for ${item.activity.title}.`,
      });
      await load();
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setBusyId(null);
    }
  }

  const hasPrev = offset > 0;
  const hasNext = offset + PAGE_SIZE < total;

  return (
    <div className="stack-lg">
      <PageHeader
        title="My Registrations"
        subtitle="Track your registered activities, cancel seats, or re-register while capacity remains."
        actions={
          <Link to="/activities" className="btn btn-secondary">
            Browse Activities
          </Link>
        }
      />

      {actionNotice && (
        <StatusAlert kind="success" title={actionNotice.title} message={actionNotice.message} />
      )}
      {error && (
        <StatusAlert
          kind="error"
          title={error.title}
          message={error.message}
          details={error.details}
        />
      )}

      {loading ? (
        <p className="muted">Loading registrations…</p>
      ) : items.length === 0 ? (
        <div className="card empty-state">
          <p>You have not registered for any activities yet.</p>
          <Link to="/activities" className="btn btn-primary">
            Explore Published Activities
          </Link>
        </div>
      ) : (
        <>
          <ul className="card item-list">
            {items.map((item) => {
              const isBusy = busyId === item.registration_id;
              return (
                <li key={item.registration_id} className="item-row">
                  <div className="stack-xs">
                    <div className="card-meta">
                      <Link to={`/activities/${item.activity.id}`} className="item-title">
                        {item.activity.title}
                      </Link>
                      <span
                        className={`badge ${item.status === 'registered' ? 'badge-ok' : 'badge-neutral'}`}
                      >
                        {item.status}
                      </span>
                      {item.activity.status !== 'published' && (
                        <span className="badge badge-danger">{item.activity.status}</span>
                      )}
                    </div>
                    <div className="muted small">
                      {formatDateTime(item.activity.starts_at)} · {item.activity.venue}
                    </div>
                    <div className="muted small">
                      Registered {formatDateTime(item.registered_at)}
                      {item.cancelled_at ? ` · Cancelled ${formatDateTime(item.cancelled_at)}` : ''}
                    </div>
                  </div>

                  <div className="button-row">
                    <Link to={`/activities/${item.activity.id}`} className="btn btn-secondary btn-sm">
                      Details
                    </Link>
                    {item.status === 'registered' ? (
                      <button
                        type="button"
                        className="btn btn-danger btn-sm"
                        disabled={isBusy}
                        onClick={() => handleCancel(item.registration_id)}
                      >
                        {isBusy ? 'Cancelling…' : 'Cancel'}
                      </button>
                    ) : (
                      <button
                        type="button"
                        className="btn btn-primary btn-sm"
                        disabled={isBusy || item.activity.status !== 'published'}
                        onClick={() => handleReRegister(item)}
                      >
                        {isBusy ? 'Working…' : 'Re-register'}
                      </button>
                    )}
                  </div>
                </li>
              );
            })}
          </ul>

          <div className="pagination">
            <span className="muted small">
              Showing {offset + 1}–{Math.min(offset + items.length, total)} of {total}
            </span>
            <div className="pagination-buttons">
              <button
                type="button"
                className="btn btn-secondary btn-sm"
                disabled={!hasPrev}
                onClick={() => setOffset(Math.max(0, offset - PAGE_SIZE))}
              >
                Previous
              </button>
              <button
                type="button"
                className="btn btn-secondary btn-sm"
                disabled={!hasNext}
                onClick={() => setOffset(offset + PAGE_SIZE)}
              >
                Next
              </button>
            </div>
          </div>
        </>
      )}
    </div>
  );
}

import { useCallback, useEffect, useState } from 'react';
import { cancelRegistration, isEndpointUnavailable, listMyRegistrations } from '../api/client';
import type { StudentRegistrationItem } from '../api/types';
import { PageHeader, StatusAlert } from '../components/StatusAlert';
import { Link } from '../router';
import { formatApiError, formatDateTime } from '../utils/format';

/**
 * Student "My Registrations" view (SRS §5: GET /api/users/me/registrations,
 * DELETE /api/registrations/{registrationId}).
 * TODO (#49): Wire end-to-end verification once #49 merges into main.
 */
export function MyRegistrationsPage() {
  const [items, setItems] = useState<StudentRegistrationItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [todoNotice, setTodoNotice] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [actionNotice, setActionNotice] = useState<string | null>(null);
  const [cancellingId, setCancellingId] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await listMyRegistrations();
      setItems(Array.isArray(res) ? res : res.items);
      setTodoNotice(false);
    } catch (err) {
      if (isEndpointUnavailable(err)) {
        setTodoNotice(true);
      } else {
        setError(formatApiError(err).message);
      }
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  async function handleCancel(registrationId: string) {
    setCancellingId(registrationId);
    setError(null);
    setActionNotice(null);
    try {
      await cancelRegistration(registrationId);
      setActionNotice('Registration cancelled.');
      await load();
    } catch (err) {
      if (isEndpointUnavailable(err)) {
        setTodoNotice(true);
      } else {
        setError(formatApiError(err).message);
      }
    } finally {
      setCancellingId(null);
    }
  }

  return (
    <div className="stack-lg">
      <PageHeader
        title="My Registrations"
        subtitle="Track your registered activities and cancel seats if your schedule changes."
        actions={
          <Link to="/activities" className="btn btn-secondary">
            Browse Activities
          </Link>
        }
      />

      {todoNotice && (
        <StatusAlert
          kind="todo"
          title="Pending backend (#49)"
          message="This page is wired against SRS §5 (GET /api/users/me/registrations and DELETE /api/registrations/{registrationId}) and will activate once #49 merges."
        />
      )}

      {actionNotice && <StatusAlert kind="success" message={actionNotice} />}
      {error && <StatusAlert kind="error" message={error} />}

      {loading ? (
        <p className="muted">Loading registrations…</p>
      ) : !todoNotice && items.length === 0 ? (
        <div className="card empty-state">
          <p>You have not registered for any activities yet.</p>
          <Link to="/activities" className="btn btn-primary">
            Explore Published Activities
          </Link>
        </div>
      ) : !todoNotice ? (
        <ul className="card item-list">
          {items.map((item) => (
            <li key={item.registration_id} className="item-row">
              <div className="stack-xs">
                <div className="card-meta">
                  <Link to={`/activities/${item.activity_id}`} className="item-title">
                    {item.activity?.title ?? `Activity ${item.activity_id}`}
                  </Link>
                  <span
                    className={`badge ${item.status === 'registered' ? 'badge-ok' : 'badge-neutral'}`}
                  >
                    {item.status}
                  </span>
                </div>
                <div className="muted small">
                  {item.activity?.starts_at ? formatDateTime(item.activity.starts_at) : ''}
                  {item.activity?.venue ? ` · ${item.activity.venue}` : ''}
                </div>
              </div>

              <div className="button-row">
                <Link to={`/activities/${item.activity_id}`} className="btn btn-secondary btn-sm">
                  Details
                </Link>
                {item.status === 'registered' && (
                  <button
                    type="button"
                    className="btn btn-danger btn-sm"
                    disabled={cancellingId === item.registration_id}
                    onClick={() => handleCancel(item.registration_id)}
                  >
                    {cancellingId === item.registration_id ? 'Cancelling…' : 'Cancel'}
                  </button>
                )}
              </div>
            </li>
          ))}
        </ul>
      ) : null}
    </div>
  );
}

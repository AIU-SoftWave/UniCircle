import { useCallback, useEffect, useMemo, useState, type FormEvent } from 'react';
import { listActivities, listStudentFamilies } from '../api/client';
import type { Activity, StudentFamily } from '../api/types';
import { useAuth } from '../auth/useAuth';
import { CapacityMeter, PageHeader, StatusAlert } from '../components/StatusAlert';
import { Link } from '../router';
import { formatApiError, formatCategory, formatDateTime } from '../utils/format';

const PAGE_SIZE = 12;

export function ActivitiesPage() {
  const { user } = useAuth();
  const [families, setFamilies] = useState<StudentFamily[]>([]);
  const [activities, setActivities] = useState<Activity[]>([]);
  const [total, setTotal] = useState(0);
  const [offset, setOffset] = useState(0);

  // Filter form state
  const [familyId, setFamilyId] = useState('');
  const [fromDate, setFromDate] = useState('');
  const [toDate, setToDate] = useState('');

  // Applied filters
  const [applied, setApplied] = useState({ familyId: '', fromDate: '', toDate: '' });

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<{ title?: string; message: string; details: string[] } | null>(
    null,
  );

  const familyMap = useMemo(() => {
    const map = new Map<string, StudentFamily>();
    for (const f of families) map.set(f.id, f);
    return map;
  }, [families]);

  useEffect(() => {
    let active = true;
    listStudentFamilies(100, 0)
      .then((page) => {
        if (active) setFamilies(page.items);
      })
      .catch(() => {
        // Non-fatal: activities can still load without family labels.
      });
    return () => {
      active = false;
    };
  }, []);

  const loadActivities = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const fromIso = applied.fromDate
        ? new Date(`${applied.fromDate}T00:00:00Z`).toISOString()
        : undefined;
      const toIso = applied.toDate
        ? new Date(`${applied.toDate}T23:59:59Z`).toISOString()
        : undefined;
      const page = await listActivities({
        family_id: applied.familyId || undefined,
        from: fromIso,
        to: toIso,
        limit: PAGE_SIZE,
        offset,
      });
      setActivities(page.items);
      setTotal(page.total);
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setLoading(false);
    }
  }, [applied, offset]);

  useEffect(() => {
    void loadActivities();
  }, [loadActivities]);

  function handleApplyFilters(e: FormEvent) {
    e.preventDefault();
    setOffset(0);
    setApplied({ familyId, fromDate, toDate });
  }

  function handleResetFilters() {
    setFamilyId('');
    setFromDate('');
    setToDate('');
    setOffset(0);
    setApplied({ familyId: '', fromDate: '', toDate: '' });
  }

  const isOrganizerOrAdmin = user?.role === 'organizer' || user?.role === 'admin';
  const hasPrev = offset > 0;
  const hasNext = offset + PAGE_SIZE < total;

  return (
    <div className="stack-lg">
      <PageHeader
        title="Activities"
        subtitle="Browse upcoming campus activities and filter by student family or schedule."
        actions={
          isOrganizerOrAdmin ? (
            <Link to="/organizer/new" className="btn btn-primary">
              + Create Activity
            </Link>
          ) : undefined
        }
      />

      <form className="card filter-bar" onSubmit={handleApplyFilters}>
        <label className="field">
          <span>Student Family</span>
          <select value={familyId} onChange={(e) => setFamilyId(e.target.value)}>
            <option value="">All families</option>
            {families.map((f) => (
              <option key={f.id} value={f.id}>
                {f.name} ({formatCategory(f.category)})
              </option>
            ))}
          </select>
        </label>

        <label className="field">
          <span>Starts From</span>
          <input type="date" value={fromDate} onChange={(e) => setFromDate(e.target.value)} />
        </label>

        <label className="field">
          <span>Starts Until</span>
          <input type="date" value={toDate} onChange={(e) => setToDate(e.target.value)} />
        </label>

        <div className="filter-actions">
          <button type="submit" className="btn btn-primary">
            Apply
          </button>
          <button type="button" className="btn btn-secondary" onClick={handleResetFilters}>
            Reset
          </button>
        </div>
      </form>

      {error && (
        <StatusAlert
          kind="error"
          title={error.title}
          message={error.message}
          details={error.details}
        />
      )}

      {loading ? (
        <p className="muted">Loading activities…</p>
      ) : activities.length === 0 ? (
        <div className="card empty-state">
          <p>No activities match the selected filters.</p>
          {isOrganizerOrAdmin && (
            <Link to="/organizer/new" className="btn btn-primary">
              Post the first activity
            </Link>
          )}
        </div>
      ) : (
        <>
          <div className="activity-grid">
            {activities.map((activity) => {
              const family = familyMap.get(activity.student_family_id);
              const canManage =
                user?.role === 'admin' ||
                (user?.role === 'organizer' && family?.organizer_id === user.id);
              return (
                <article key={activity.id} className="card activity-card">
                  <div className="card-meta">
                    <span className="badge badge-neutral">
                      {family ? family.name : 'Student Family'}
                    </span>
                    {activity.status !== 'published' && (
                      <span
                        className={`badge ${activity.status === 'archived' ? 'badge-danger' : 'badge-neutral'}`}
                      >
                        {activity.status}
                      </span>
                    )}
                    {family && (
                      <span className="muted small">{formatCategory(family.category)}</span>
                    )}
                  </div>

                  <h2 className="activity-title">
                    <Link to={`/activities/${activity.id}`}>{activity.title}</Link>
                  </h2>

                  <dl className="detail-list compact">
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

                  <div className="card-footer">
                    <Link to={`/activities/${activity.id}`} className="btn btn-secondary btn-sm">
                      View details
                    </Link>
                    {canManage && (
                      <Link
                        to={`/organizer/activities/${activity.id}`}
                        className="btn btn-ghost btn-sm"
                      >
                        Manage
                      </Link>
                    )}
                  </div>
                </article>
              );
            })}
          </div>

          <div className="pagination">
            <span className="muted small">
              Showing {offset + 1}–{Math.min(offset + activities.length, total)} of {total}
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

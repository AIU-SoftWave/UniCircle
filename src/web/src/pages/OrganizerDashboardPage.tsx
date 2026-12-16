import { useEffect, useMemo, useState } from 'react';
import { listActivities, listStudentFamilies } from '../api/client';
import type { Activity, StudentFamily } from '../api/types';
import { useAuth } from '../auth/useAuth';
import { CapacityMeter, PageHeader, StatusAlert } from '../components/StatusAlert';
import { Link } from '../router';
import { formatApiError, formatDateTime } from '../utils/format';

export function OrganizerDashboardPage() {
  const { user } = useAuth();
  const [activities, setActivities] = useState<Activity[]>([]);
  const [families, setFamilies] = useState<StudentFamily[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const familyMap = useMemo(() => {
    const map = new Map<string, StudentFamily>();
    for (const f of families) map.set(f.id, f);
    return map;
  }, [families]);

  useEffect(() => {
    let active = true;
    Promise.all([listActivities({ limit: 50, offset: 0 }), listStudentFamilies(100, 0)])
      .then(([actPage, famPage]) => {
        if (!active) return;
        setActivities(actPage.items);
        setFamilies(famPage.items);
      })
      .catch((err) => {
        if (active) setError(formatApiError(err).message);
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  return (
    <div className="stack-lg">
      <PageHeader
        title="Organizer Studio"
        subtitle="Create activities, edit capacity, archive events, upload versioned posters/rulebooks, and export attendee rosters."
        actions={
          <Link to="/organizer/new" className="btn btn-primary">
            + Create Activity
          </Link>
        }
      />

      {error && <StatusAlert kind="error" message={error} />}

      {loading ? (
        <p className="muted">Loading activities…</p>
      ) : activities.length === 0 ? (
        <div className="card empty-state">
          <p>No activities found yet.</p>
          <Link to="/organizer/new" className="btn btn-primary">
            Create your first activity
          </Link>
        </div>
      ) : (
        <ul className="card item-list">
          {activities.map((activity) => {
            const family = familyMap.get(activity.student_family_id);
            const isOwner = user?.role === 'admin' || family?.organizer_id === user?.id;
            return (
              <li key={activity.id} className="item-row">
                <div className="stack-xs">
                  <div className="card-meta">
                    <Link to={`/organizer/activities/${activity.id}`} className="item-title">
                      {activity.title}
                    </Link>
                    <span className="badge badge-neutral">{family?.name ?? 'Family'}</span>
                    <span
                      className={`badge ${activity.status === 'archived' ? 'badge-danger' : 'badge-ok'}`}
                    >
                      {activity.status}
                    </span>
                    {user?.role === 'organizer' && isOwner && (
                      <span className="badge badge-role-organizer">Your family</span>
                    )}
                  </div>
                  <div className="muted small">
                    {formatDateTime(activity.starts_at)} · {activity.venue}
                  </div>
                  <CapacityMeter
                    registered={activity.registered_count}
                    capacity={activity.seat_capacity}
                    remainingSeats={activity.remaining_seats}
                  />
                </div>

                <div className="button-row">
                  <Link
                    to={`/organizer/activities/${activity.id}`}
                    className={`btn btn-sm ${isOwner ? 'btn-primary' : 'btn-secondary'}`}
                  >
                    Manage
                  </Link>
                  <Link to={`/activities/${activity.id}`} className="btn btn-secondary btn-sm">
                    Public View
                  </Link>
                </div>
              </li>
            );
          })}
        </ul>
      )}
    </div>
  );
}

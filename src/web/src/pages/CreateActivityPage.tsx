import { useEffect, useState, type FormEvent } from 'react';
import { createActivity, listStudentFamilies } from '../api/client';
import type { StudentFamily } from '../api/types';
import { useAuth } from '../auth/useAuth';
import { PageHeader, StatusAlert } from '../components/StatusAlert';
import { Link } from '../router';
import { useRouter } from '../useRouter';
import { formatApiError, formatCategory } from '../utils/format';

export function CreateActivityPage() {
  const { user } = useAuth();
  const { navigate } = useRouter();
  const [families, setFamilies] = useState<StudentFamily[]>([]);
  const [studentFamilyId, setStudentFamilyId] = useState('');
  const [title, setTitle] = useState('');
  const [startsAt, setStartsAt] = useState('');
  const [endsAt, setEndsAt] = useState('');
  const [venue, setVenue] = useState('');
  const [seatCapacity, setSeatCapacity] = useState('50');

  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<{ title?: string; message: string; details: string[] } | null>(
    null,
  );

  useEffect(() => {
    let active = true;
    listStudentFamilies(100, 0)
      .then((page) => {
        if (!active) return;
        setFamilies(page.items);
        if (page.items.length > 0) {
          const owned = page.items.find((f) => f.organizer_id === user?.id);
          setStudentFamilyId((prev) => prev || (owned ?? page.items[0]).id);
        }
      })
      .catch((err) => {
        if (active) setError(formatApiError(err));
      });
    return () => {
      active = false;
    };
  }, [user?.id]);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      const created = await createActivity({
        student_family_id: studentFamilyId,
        title: title.trim(),
        starts_at: new Date(startsAt).toISOString(),
        ends_at: new Date(endsAt).toISOString(),
        venue: venue.trim(),
        seat_capacity: Number.parseInt(seatCapacity, 10),
      });
      navigate(`/organizer/activities/${created.id}`);
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="stack-lg">
      <Link to="/organizer" className="back-link">
        ← Back to Organizer Studio
      </Link>

      <PageHeader
        title="Create Activity"
        subtitle="Publish a new activity under a student family you manage (admins may post to any family)."
      />

      {error && (
        <StatusAlert
          kind="error"
          title={error.title}
          message={error.message}
          details={error.details}
        />
      )}

      <form onSubmit={handleSubmit} className="card stack">
        <label className="field">
          <span>Student Family</span>
          <select
            required
            value={studentFamilyId}
            onChange={(e) => setStudentFamilyId(e.target.value)}
          >
            {families.map((f) => {
              const isOwned = user?.role === 'organizer' && f.organizer_id === user.id;
              return (
                <option key={f.id} value={f.id}>
                  {f.name} ({formatCategory(f.category)})
                  {isOwned ? ' — Your family' : ''}
                </option>
              );
            })}
          </select>
        </label>

        <label className="field">
          <span>Activity Title</span>
          <input
            type="text"
            required
            maxLength={200}
            placeholder="Synthetic Hackathon Kickoff"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
          />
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
            <input
              type="text"
              required
              maxLength={200}
              placeholder="Campus Hall A"
              value={venue}
              onChange={(e) => setVenue(e.target.value)}
            />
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
          <button type="submit" className="btn btn-primary" disabled={submitting}>
            {submitting ? 'Publishing…' : 'Create & Publish Activity'}
          </button>
          <Link to="/organizer" className="btn btn-secondary">
            Cancel
          </Link>
        </div>
      </form>
    </div>
  );
}

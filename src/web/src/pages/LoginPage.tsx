import { useState, type FormEvent } from 'react';
import { useAuth } from '../auth/useAuth';
import { StatusAlert } from '../components/StatusAlert';
import { useRouter } from '../useRouter';
import { formatApiError } from '../utils/format';

export function LoginPage() {
  const { login } = useAuth();
  const { navigate } = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<{ title?: string; message: string; details: string[] } | null>(
    null,
  );

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await login({ email: email.trim(), password });
      navigate('/activities', { replace: true });
    } catch (err) {
      setError(formatApiError(err));
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="auth-container">
      <section className="card auth-card">
        <h1>Sign in to UniCircle</h1>
        <p className="muted">
          Use your synthetic campus account to browse activities, manage registrations, or organize
          student family events.
        </p>

        {error && (
          <StatusAlert
            kind="error"
            title={error.title}
            message={error.message}
            details={error.details}
          />
        )}

        <form onSubmit={handleSubmit} className="stack">
          <label className="field">
            <span>Email</span>
            <input
              type="email"
              name="email"
              autoComplete="username"
              required
              placeholder="student1@example.test"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
            />
          </label>

          <label className="field">
            <span>Password</span>
            <input
              type="password"
              name="password"
              autoComplete="current-password"
              required
              value={password}
              onChange={(e) => setPassword(e.target.value)}
            />
          </label>

          <button type="submit" className="btn btn-primary" disabled={submitting}>
            {submitting ? 'Signing in…' : 'Sign in'}
          </button>
        </form>

        <div className="auth-hint">
          <strong>Synthetic demo accounts</strong>
          <p className="muted">
            Seeded roles use <code>student1@example.test</code>, <code>organizer1@example.test</code>,{' '}
            <code>organizer2@example.test</code>, or <code>admin1@example.test</code> with the
            environment&apos;s configured <code>SEED_USER_PASSWORD</code>.
          </p>
        </div>
      </section>
    </div>
  );
}

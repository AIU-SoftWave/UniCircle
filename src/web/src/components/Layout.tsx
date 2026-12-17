import { useState, type ReactNode } from 'react';
import { useAuth } from '../auth/useAuth';
import { Link } from '../router';
import { useRouter } from '../useRouter';
import { formatRole } from '../utils/format';

export function Layout({ children }: { children: ReactNode }) {
  const { user, logout } = useAuth();
  const { pathname, navigate } = useRouter();
  const [signingOut, setSigningOut] = useState(false);

  const isOrganizerOrAdmin = user?.role === 'organizer' || user?.role === 'admin';
  const isStudent = user?.role === 'student';

  async function handleLogout() {
    setSigningOut(true);
    try {
      await logout();
    } finally {
      setSigningOut(false);
      navigate('/login', { replace: true });
    }
  }

  function navClass(prefix: string, exact = false): string {
    const active = exact ? pathname === prefix : pathname === prefix || pathname.startsWith(`${prefix}/`);
    return active ? 'nav-link nav-link-active' : 'nav-link';
  }

  return (
    <div className="app-shell">
      <header className="topbar">
        <div className="topbar-inner">
          <div className="topbar-left">
            <Link to={user ? '/activities' : '/login'} className="brand">
              UniCircle
            </Link>
            {user && (
              <nav className="nav" aria-label="Primary navigation">
                <Link to="/activities" className={navClass('/activities')}>
                  Activities
                </Link>
                {isStudent && (
                  <>
                    <Link to="/registrations" className={navClass('/registrations')}>
                      My Registrations
                    </Link>
                    <Link to="/cv" className={navClass('/cv')}>
                      My CV
                    </Link>
                  </>
                )}
                {isOrganizerOrAdmin && (
                  <>
                    <Link to="/organizer" className={navClass('/organizer', true)}>
                      Organizer Studio
                    </Link>
                    <Link to="/organizer/new" className={navClass('/organizer/new', true)}>
                      New Activity
                    </Link>
                  </>
                )}
                <Link to="/tokens" className={navClass('/tokens')}>
                  MCP Tokens
                </Link>
                <Link to="/assistant" className={navClass('/assistant')}>
                  AI Assistant
                </Link>
              </nav>
            )}
          </div>

          {user && (
            <div className="topbar-right">
              <div className="user-pill">
                <span className="user-email">{user.email}</span>
                <span className={`badge badge-role-${user.role}`}>{formatRole(user.role)}</span>
              </div>
              <button
                type="button"
                className="btn btn-secondary btn-sm"
                onClick={handleLogout}
                disabled={signingOut}
              >
                {signingOut ? 'Signing out…' : 'Sign out'}
              </button>
            </div>
          )}
        </div>
      </header>

      <main className="main-content">{children}</main>

      <footer className="footer">
        <div className="footer-inner">
          <span>UniCircle Student Activity Hub — CSE363 Cloud Computing</span>
          <span className="muted">Synthetic demo data only</span>
        </div>
      </footer>
    </div>
  );
}

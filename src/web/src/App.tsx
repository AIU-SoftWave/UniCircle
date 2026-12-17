import { useEffect } from 'react';
import { AuthProvider } from './auth/AuthContext';
import { useAuth } from './auth/useAuth';
import { Layout } from './components/Layout';
import { StatusAlert } from './components/StatusAlert';
import { ActivitiesPage } from './pages/ActivitiesPage';
import { ActivityDetailPage } from './pages/ActivityDetailPage';
import { AssistantPage } from './pages/AssistantPage';
import { CreateActivityPage } from './pages/CreateActivityPage';
import { LoginPage } from './pages/LoginPage';
import { ManageActivityPage } from './pages/ManageActivityPage';
import { MyCvPage } from './pages/MyCvPage';
import { MyRegistrationsPage } from './pages/MyRegistrationsPage';
import { OrganizerDashboardPage } from './pages/OrganizerDashboardPage';
import { TokensPage } from './pages/TokensPage';
import { Link, RouterProvider } from './router';
import { useRouter } from './useRouter';

function AppRoutes() {
  const { user, loading } = useAuth();
  const { pathname, navigate } = useRouter();

  useEffect(() => {
    if (loading) return;
    if (!user && pathname !== '/login') {
      navigate('/login', { replace: true });
    } else if (user && (pathname === '/' || pathname === '/login')) {
      navigate('/activities', { replace: true });
    }
  }, [user, loading, pathname, navigate]);

  if (loading) {
    return (
      <Layout>
        <p className="muted">Checking session…</p>
      </Layout>
    );
  }

  if (!user) {
    return (
      <Layout>
        <LoginPage />
      </Layout>
    );
  }

  const isStudent = user.role === 'student';
  const isOrganizerOrAdmin = user.role === 'organizer' || user.role === 'admin';

  // Route matching
  if (pathname === '/' || pathname === '/activities') {
    return (
      <Layout>
        <ActivitiesPage />
      </Layout>
    );
  }

  const activityDetailMatch = /^\/activities\/([^/]+)$/.exec(pathname);
  if (activityDetailMatch) {
    return (
      <Layout>
        <ActivityDetailPage activityId={decodeURIComponent(activityDetailMatch[1])} />
      </Layout>
    );
  }

  if (pathname === '/registrations') {
    return (
      <Layout>
        {isStudent ? (
          <MyRegistrationsPage />
        ) : (
          <StatusAlert
            kind="error"
            title="Student role required"
            message="Only student accounts have personal activity registrations."
          />
        )}
      </Layout>
    );
  }

  if (pathname === '/cv') {
    return (
      <Layout>
        {isStudent ? (
          <MyCvPage />
        ) : (
          <StatusAlert
            kind="error"
            title="Student role required"
            message="Only student accounts can upload or download a synthetic CV."
          />
        )}
      </Layout>
    );
  }

  if (pathname === '/organizer') {
    return (
      <Layout>
        {isOrganizerOrAdmin ? (
          <OrganizerDashboardPage />
        ) : (
          <StatusAlert
            kind="error"
            title="Organizer or Admin role required"
            message="You do not have permission to access the Organizer Studio."
          />
        )}
      </Layout>
    );
  }

  if (pathname === '/organizer/new') {
    return (
      <Layout>
        {isOrganizerOrAdmin ? (
          <CreateActivityPage />
        ) : (
          <StatusAlert
            kind="error"
            title="Organizer or Admin role required"
            message="Only family organizers and admins can create activities."
          />
        )}
      </Layout>
    );
  }

  const manageMatch = /^\/organizer\/activities\/([^/]+)$/.exec(pathname);
  if (manageMatch) {
    return (
      <Layout>
        {isOrganizerOrAdmin ? (
          <ManageActivityPage activityId={decodeURIComponent(manageMatch[1])} />
        ) : (
          <StatusAlert
            kind="error"
            title="Organizer or Admin role required"
            message="Only family organizers and admins can manage activities."
          />
        )}
      </Layout>
    );
  }

  if (pathname === '/tokens') {
    return (
      <Layout>
        <TokensPage />
      </Layout>
    );
  }

  if (pathname === '/assistant') {
    return (
      <Layout>
        <AssistantPage />
      </Layout>
    );
  }

  return (
    <Layout>
      <div className="card empty-state">
        <h1>Page not found</h1>
        <p className="muted">No view matches {pathname}.</p>
        <Link to="/activities" className="btn btn-primary">
          Go to Activities
        </Link>
      </div>
    </Layout>
  );
}

export function App() {
  return (
    <RouterProvider>
      <AuthProvider>
        <AppRoutes />
      </AuthProvider>
    </RouterProvider>
  );
}

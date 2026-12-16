import { useCallback, useEffect, useState, type ReactNode } from 'react';
import {
  clearCsrfToken,
  getCurrentUser,
  login as apiLogin,
  logout as apiLogout,
  refreshCsrfToken,
} from '../api/client';
import type { LoginRequest, User } from '../api/types';
import { AuthContext } from './useAuth';

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);

  const reloadUser = useCallback(async () => {
    try {
      const me = await getCurrentUser();
      setUser(me);
      // Hydrate in-memory CSRF token for an already-signed-in browser session.
      await refreshCsrfToken();
    } catch {
      setUser(null);
      clearCsrfToken();
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void reloadUser();
  }, [reloadUser]);

  const login = useCallback(async (req: LoginRequest) => {
    const res = await apiLogin(req);
    setUser(res.user);
    return res.user;
  }, []);

  const logout = useCallback(async () => {
    await apiLogout();
    setUser(null);
  }, []);

  return (
    <AuthContext.Provider value={{ user, loading, login, logout, reloadUser }}>
      {children}
    </AuthContext.Provider>
  );
}

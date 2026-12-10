import { StrictMode, useCallback, useEffect, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { api, session, setSignedOutHandler } from './api';
import { Layout } from './Layout';
import { Login } from './pages/Login';
import './styles.css';
import type { Me, Meta } from './types';
import { AppContext, ErrorBox, Spinner, ToastProvider, errorText } from './ui';

function App() {
  const [me, setMe] = useState<Me | null>(null);
  const [meta, setMeta] = useState<Meta | null>(null);
  const [booting, setBooting] = useState(!!session.get());
  const [bootError, setBootError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const load = useCallback(async () => {
    setBootError(null);
    try {
      const [m, mt] = await Promise.all([api.me(), api.meta()]);
      setMe(m);
      setMeta(mt);
    } catch (e) {
      if (session.get()) setBootError(errorText(e));
    } finally {
      setBooting(false);
    }
  }, []);

  useEffect(() => {
    setSignedOutHandler(() => {
      setMe(null);
      setMeta(null);
      setNotice('Your session ended. Please sign in again.');
    });
    if (session.get()) void load();
  }, [load]);

  const signOut = useCallback(() => {
    void api.logout().catch(() => undefined);
    session.clear();
    setMe(null);
    setMeta(null);
    setNotice('You have signed out.');
    window.location.hash = '/';
  }, []);

  if (booting) return <Spinner />;
  if (bootError)
    return (
      <div className="login">
        <div className="card">
          <ErrorBox text={bootError} onRetry={() => { setBooting(true); void load(); }} />
          <button className="btn ghost block" style={{ marginTop: 12 }} onClick={signOut}>
            Sign in again
          </button>
        </div>
      </div>
    );
  if (!me || !meta)
    return (
      <Login
        notice={notice}
        onSignedIn={(m) => {
          setMe(m);
          setNotice(null);
          setBooting(true);
          void load();
        }}
      />
    );

  return (
    <AppContext.Provider
      value={{
        me,
        meta,
        can: (p) => me.permissions.includes(p),
        signOut,
        refreshMe: async () => setMe(await api.me()),
      }}
    >
      <Layout />
    </AppContext.Provider>
  );
}

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <ToastProvider>
      <App />
    </ToastProvider>
  </StrictMode>,
);

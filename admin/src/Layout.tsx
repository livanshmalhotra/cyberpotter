import { useEffect, useState, type ReactNode } from 'react';
import { Account } from './pages/Account';
import { Audit } from './pages/Audit';
import { ContentEditor } from './pages/ContentEditor';
import { ContentList } from './pages/ContentList';
import { Dashboard } from './pages/Dashboard';
import { Staff } from './pages/Staff';
import { Users } from './pages/Users';
import type { Permission } from './types';
import { Icon, useApp, useRoute } from './ui';

interface NavItem {
  path: string;
  label: string;
  icon: string;
  needs?: Permission;
}

const NAV: NavItem[] = [
  { path: '/', label: 'Dashboard', icon: 'dashboard', needs: 'analytics.read' },
  { path: '/content', label: 'Content', icon: 'content', needs: 'content.read' },
  { path: '/users', label: 'App users', icon: 'users', needs: 'users.read' },
  { path: '/staff', label: 'Staff', icon: 'staff', needs: 'admins.manage' },
  { path: '/audit', label: 'Audit log', icon: 'audit', needs: 'audit.read' },
  { path: '/account', label: 'My account', icon: 'account' },
];

const isActive = (item: string, path: string) =>
  item === '/' ? path === '/' : path === item || path.startsWith(item + '/');

export function Layout() {
  const { me, can, signOut } = useApp();
  const path = useRoute();
  const [menuOpen, setMenuOpen] = useState(false);
  const nav = NAV.filter((n) => !n.needs || can(n.needs));

  useEffect(() => {
    setMenuOpen(false);
    window.scrollTo(0, 0);
  }, [path]);

  let page: ReactNode;
  const [, section, id] = path.split('/');
  const allowed = (p: Permission) => can(p);
  if (path === '/' && allowed('analytics.read')) page = <Dashboard />;
  else if (section === 'content' && allowed('content.read'))
    page = id ? <ContentEditor key={id} id={id === 'new' ? null : decodeURIComponent(id)} /> : <ContentList />;
  else if (section === 'users' && allowed('users.read')) page = <Users />;
  else if (section === 'staff' && allowed('admins.manage')) page = <Staff />;
  else if (section === 'audit' && allowed('audit.read')) page = <Audit />;
  else if (section === 'account' || path === '/') page = <Account />;
  else
    page = (
      <div className="card empty">
        <h2>Not available</h2>
        <p>This page doesn't exist, or your role doesn't include it.</p>
        <a className="btn" href="#/">
          Go to the start
        </a>
      </div>
    );

  return (
    <div className="shell">
      <div className="topbar">
        <button className="icon-btn" aria-label="Open menu" onClick={() => setMenuOpen(true)}>
          <Icon name="menu" />
        </button>
        <b style={{ fontFamily: 'var(--font-head)', color: 'var(--navy)' }}>Cyber Potter Admin</b>
      </div>
      {menuOpen && <div className="scrim" onClick={() => setMenuOpen(false)} />}
      <nav className={`side${menuOpen ? ' open' : ''}`} aria-label="Main">
        <div className="brand">
          <img src="/admin/icon.svg" alt="" />
          <div>
            <b>Cyber Potter</b>
            <span>Admin panel</span>
          </div>
        </div>
        <div className="nav">
          {nav.map((n) => (
            <a key={n.path} href={`#${n.path}`} aria-current={isActive(n.path, path) ? 'page' : undefined}>
              <Icon name={n.icon} />
              {n.label}
            </a>
          ))}
        </div>
        <div className="side-foot">
          <b>{me.name}</b>
          <span className="muted">{me.roleLabel}</span>
          <button className="btn ghost sm block" style={{ marginTop: 10, justifyContent: 'flex-start' }} onClick={signOut}>
            <Icon name="logout" /> Sign out
          </button>
        </div>
      </nav>
      <main className="main">{page}</main>
    </div>
  );
}

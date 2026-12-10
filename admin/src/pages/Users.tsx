import { useEffect, useState } from 'react';
import { api } from '../api';
import type { AppUser } from '../types';
import { Confirm, ErrorBox, PageHead, Pager, Spinner, fmtDate, fmtDateTime, fmtNum, timeAgo, useApp, useDebounced, useLabels, useLoad, useToast } from '../ui';

const CONSENT: Record<string, string> = {
  confirmed: 'Guardian agreed',
  pending: 'Waiting for guardian',
  withdrawn: 'Guardian withdrew',
  none: 'No guardian record',
};

export function Users() {
  const { meta, can } = useApp();
  const L = useLabels();
  const toast = useToast();
  const manage = can('users.manage');
  const [q, setQ] = useState('');
  const [userType, setUserType] = useState('');
  const [ageBand, setAgeBand] = useState('');
  const [status, setStatus] = useState('');
  const [page, setPage] = useState(1);
  const query = useDebounced(q.trim());
  const [action, setAction] = useState<{ kind: 'suspend' | 'reactivate' | 'delete'; user: AppUser } | null>(null);

  useEffect(() => setPage(1), [query, userType, ageBand, status]);
  const { data, error, loading, reload } = useLoad(() => api.users({ q: query, userType, ageBand, status, page }), [query, userType, ageBand, status, page]);

  return (
    <>
      <PageHead title="App users" sub="People registered in the Cyber Potter app. Mobile numbers are masked." />

      <div className="filters">
        <input className="input search" type="search" placeholder="Name, institute, or a full 10-digit mobile number" value={q} onChange={(e) => setQ(e.target.value)} aria-label="Search users" />
        <select className="input" value={userType} onChange={(e) => setUserType(e.target.value)} aria-label="User type">
          <option value="">Any user type</option>
          {meta.userTypes.map((u) => (
            <option key={u.id} value={u.id}>
              {u.label}
            </option>
          ))}
        </select>
        <select className="input" value={ageBand} onChange={(e) => setAgeBand(e.target.value)} aria-label="Age group">
          <option value="">Any age</option>
          {meta.ageBands.map((b) => (
            <option key={b.id} value={b.id}>
              {b.label}
            </option>
          ))}
        </select>
        <select className="input" value={status} onChange={(e) => setStatus(e.target.value)} aria-label="Account status">
          <option value="">Active and suspended</option>
          <option value="active">Active</option>
          <option value="suspended">Suspended</option>
        </select>
      </div>

      <div className="card">
        {error ? (
          <ErrorBox text={error} onRetry={reload} />
        ) : loading && !data ? (
          <Spinner />
        ) : !data?.items.length ? (
          <div className="empty">No users match.</div>
        ) : (
          <>
            <div className="table-wrap" style={{ opacity: loading ? 0.6 : 1 }}>
              <table>
                <thead>
                  <tr>
                    <th>Name</th>
                    <th>Type and age</th>
                    <th>Institute</th>
                    <th>Joined</th>
                    <th>Last active</th>
                    <th>Status</th>
                    {manage && <th />}
                  </tr>
                </thead>
                <tbody>
                  {data.items.map((u) => (
                    <tr key={u.id}>
                      <td className="title-cell">
                        <b>{u.name}</b>
                        <span className="small muted mono">{u.phoneMasked}</span>
                      </td>
                      <td className="small">
                        {L.userType(u.userType)}
                        <br />
                        <span className="muted">{u.ageBand ? `${L.ageBand(u.ageBand)} yrs` : '—'}</span>
                        {u.minor && (
                          <>
                            <br />
                            <span className={`badge plain ${u.guardianConsent === 'confirmed' ? 'live' : 'important'}`} style={{ marginTop: 4 }}>
                              Under 18 · {CONSENT[u.guardianConsent] ?? u.guardianConsent}
                            </span>
                          </>
                        )}
                      </td>
                      <td className="small" style={{ maxWidth: 240 }}>
                        {u.institute ? (
                          <>
                            {u.institute.name}
                            <br />
                            <span className="muted">{[u.institute.category, u.institute.city].filter(Boolean).join(' · ')}</span>
                          </>
                        ) : (
                          '—'
                        )}
                      </td>
                      <td className="small nowrap">{fmtDate(u.createdAt)}</td>
                      <td className="small nowrap" title={fmtDateTime(u.lastActiveAt)}>
                        {timeAgo(u.lastActiveAt)}
                      </td>
                      <td>{u.status === 'active' ? <span className="badge live">Active</span> : <span className="badge suspended">Suspended</span>}</td>
                      {manage && (
                        <td className="nowrap">
                          <div className="row" style={{ gap: 6, flexWrap: 'nowrap' }}>
                            {u.status === 'active' ? (
                              <button className="btn sm" onClick={() => setAction({ kind: 'suspend', user: u })}>
                                Suspend
                              </button>
                            ) : (
                              <button className="btn sm" onClick={() => setAction({ kind: 'reactivate', user: u })}>
                                Reactivate
                              </button>
                            )}
                            <button className="btn sm danger" onClick={() => setAction({ kind: 'delete', user: u })}>
                              Delete
                            </button>
                          </div>
                        </td>
                      )}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <Pager page={data.page} pageSize={data.pageSize} total={data.total} onPage={setPage} />
          </>
        )}
      </div>
      {data && <p className="small muted">{fmtNum(data.total)} matching accounts.</p>}

      {action?.kind === 'suspend' && (
        <Confirm
          title={`Suspend ${action.user.name}?`}
          body="They are signed out on every device and can't sign in until you reactivate the account. Their data is kept."
          confirmLabel="Suspend"
          danger
          onClose={() => setAction(null)}
          onConfirm={async () => {
            await api.suspendUser(action.user.id);
            toast('Account suspended.');
            reload();
          }}
        />
      )}
      {action?.kind === 'reactivate' && (
        <Confirm
          title={`Reactivate ${action.user.name}?`}
          body="They can sign in again."
          confirmLabel="Reactivate"
          onClose={() => setAction(null)}
          onConfirm={async () => {
            await api.reactivateUser(action.user.id);
            toast('Account reactivated.');
            reload();
          }}
        />
      )}
      {action?.kind === 'delete' && (
        <Confirm
          title={`Delete ${action.user.name}'s account?`}
          body="Their account and personal data are erased and they are signed out everywhere. This can't be undone. Use this for erasure requests."
          confirmLabel="Delete account"
          danger
          onClose={() => setAction(null)}
          onConfirm={async () => {
            await api.deleteUser(action.user.id);
            toast('Account deleted.');
            reload();
          }}
        />
      )}
    </>
  );
}

import { useState, type FormEvent } from 'react';
import { api, ApiError } from '../api';
import type { StaffMember } from '../types';
import { Confirm, ErrorBox, Field, Icon, Modal, PageHead, Spinner, errorText, fmtDateTime, timeAgo, useApp, useLoad, useToast } from '../ui';

const ROLE_HELP: Record<string, string> = {
  super: 'Everything, including staff accounts, app users and the audit log.',
  content: 'Write, publish and withdraw content. Sees the dashboard.',
  expert: 'Sees app users and the dashboard. Reads content.',
  analytics: 'Sees the dashboard and reads content.',
};

type Action =
  | { kind: 'add' }
  | { kind: 'edit'; s: StaffMember }
  | { kind: 'password'; s: StaffMember }
  | { kind: '2fa'; s: StaffMember }
  | { kind: 'toggle'; s: StaffMember }
  | { kind: 'temp'; email: string; password: string; isNew: boolean };

export function Staff() {
  const { me, meta } = useApp();
  const easy = !!meta.easyLogin;
  const toast = useToast();
  const { data, error, loading, reload } = useLoad(() => api.staff(), []);
  const [action, setAction] = useState<Action | null>(null);
  const close = () => setAction(null);

  return (
    <>
      <PageHead title="Staff" sub={easy ? 'People who can sign in to this panel. Easy sign-in is on: email and password only.' : 'People who can sign in to this panel. Everyone uses 2-step verification.'}>
        <button className="btn primary" onClick={() => setAction({ kind: 'add' })}>
          <Icon name="plus" /> Add staff
        </button>
      </PageHead>

      <div className="card">
        {error ? (
          <ErrorBox text={error} onRetry={reload} />
        ) : loading && !data ? (
          <Spinner />
        ) : (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Name</th>
                  <th>Role</th>
                  <th>Sign-in</th>
                  <th>Last signed in</th>
                  <th>Status</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {data?.items.map((s) => {
                  const self = s.id === me.id;
                  return (
                    <tr key={s.id}>
                      <td className="title-cell">
                        <b>
                          {s.name}
                          {self && <span className="muted small"> (you)</span>}
                        </b>
                        <span className="small muted">{s.email}</span>
                      </td>
                      <td>{s.roleLabel}</td>
                      <td className="small">
                        {easy ? (
                          <span className="badge plain">Email + password</span>
                        ) : s.mustChangePassword ? (
                          <span className="badge plain important">Hasn't signed in yet</span>
                        ) : s.twoStepOn ? (
                          <span className="badge plain live">2-step on</span>
                        ) : (
                          <span className="badge plain important">2-step not set up</span>
                        )}
                      </td>
                      <td className="small nowrap" title={fmtDateTime(s.lastLoginAt)}>
                        {timeAgo(s.lastLoginAt)}
                      </td>
                      <td>{s.status === 'active' ? <span className="badge live">Active</span> : <span className="badge disabled">Turned off</span>}</td>
                      <td>
                        <div className="row" style={{ gap: 6, flexWrap: 'nowrap', justifyContent: 'flex-end' }}>
                          <button className="btn sm" onClick={() => setAction({ kind: 'edit', s })}>
                            Edit
                          </button>
                          {!self && (
                            <>
                              <button className="btn sm" onClick={() => setAction({ kind: 'password', s })}>
                                Reset password
                              </button>
                              {!easy && (
                                <button className="btn sm" onClick={() => setAction({ kind: '2fa', s })}>
                                  Reset 2-step
                                </button>
                              )}
                              <button className={`btn sm${s.status === 'active' ? ' danger' : ''}`} onClick={() => setAction({ kind: 'toggle', s })}>
                                {s.status === 'active' ? 'Turn off' : 'Turn on'}
                              </button>
                            </>
                          )}
                        </div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <div className="card">
        <h2 style={{ marginBottom: 10 }}>What each role can do</h2>
        <ul style={{ margin: 0, paddingLeft: 18 }}>
          {Object.entries(ROLE_HELP).map(([k, v]) => (
            <li key={k}>
              <b>{data?.items.find((s) => s.role === k)?.roleLabel ?? k}</b>: {v}
            </li>
          ))}
        </ul>
      </div>

      {action?.kind === 'add' && (
        <StaffForm
          onClose={close}
          onSaved={(r) => {
            reload();
            if (r) setAction({ kind: 'temp', email: r.admin.email, password: r.temporaryPassword, isNew: true });
          }}
        />
      )}
      {action?.kind === 'edit' && (
        <StaffForm
          staff={action.s}
          self={action.s.id === me.id}
          onClose={close}
          onSaved={() => {
            toast('Saved.');
            reload();
            close();
          }}
        />
      )}
      {action?.kind === 'password' && (
        <ResetPassword
          staff={action.s}
          easy={easy}
          onClose={close}
          onDone={(password) => {
            reload();
            setAction({ kind: 'temp', email: action.s.email, password, isNew: false });
          }}
        />
      )}
      {action?.kind === '2fa' && (
        <Confirm
          title={`Reset 2-step verification for ${action.s.name}?`}
          body="Use this if they lost their phone. They are signed out and set up the authenticator app again when they next sign in."
          confirmLabel="Reset 2-step"
          onClose={close}
          onConfirm={async () => {
            await api.resetStaffTwoStep(action.s.id);
            toast('Done. They set it up again at their next sign-in.');
            reload();
          }}
        />
      )}
      {action?.kind === 'toggle' && (
        <Confirm
          title={action.s.status === 'active' ? `Turn off ${action.s.name}'s account?` : `Turn ${action.s.name}'s account back on?`}
          body={action.s.status === 'active' ? 'They are signed out at once and cannot sign in. Their actions stay in the audit log.' : 'They can sign in again with their password and authenticator app.'}
          confirmLabel={action.s.status === 'active' ? 'Turn off' : 'Turn on'}
          danger={action.s.status === 'active'}
          onClose={close}
          onConfirm={async () => {
            await api.updateStaff(action.s.id, { status: action.s.status === 'active' ? 'disabled' : 'active' });
            toast(action.s.status === 'active' ? 'Account turned off.' : 'Account turned on.');
            reload();
          }}
        />
      )}
      {action?.kind === 'temp' && (
        <Modal title={action.isNew ? 'Staff member added' : 'Password reset'} onClose={close} actions={<button className="btn primary" onClick={close}>Done</button>}>
          <p className="muted">
            Give <b>{action.email}</b> this password in person or by phone, not by email. It is shown only once.
            {!easy && ' They choose their own password when they first sign in.'}
          </p>
          <div className="secret">{action.password}</div>
          <div className="row" style={{ marginTop: 10 }}>
            <button
              className="btn sm"
              onClick={() => {
                void navigator.clipboard?.writeText(action.password).then(() => toast('Copied.'));
              }}
            >
              Copy
            </button>
            <span className="small muted">They sign in at {window.location.origin}/admin/</span>
          </div>
        </Modal>
      )}
    </>
  );
}

function StaffForm({
  staff,
  self,
  onClose,
  onSaved,
}: {
  staff?: StaffMember;
  self?: boolean;
  onClose: () => void;
  onSaved: (r?: { admin: StaffMember; temporaryPassword: string }) => void;
}) {
  const { meta } = useApp();
  const [name, setName] = useState(staff?.name ?? '');
  const [email, setEmail] = useState(staff?.email ?? '');
  const [role, setRole] = useState(staff?.role ?? 'content');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [fields, setFields] = useState<Record<string, string>>({});

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError(null);
    setFields({});
    try {
      if (staff) {
        await api.updateStaff(staff.id, self ? { name } : { name, role });
        onSaved();
      } else onSaved(await api.createStaff({ name, email, role, ...(password ? { password } : {}) }));
    } catch (err) {
      setError(errorText(err));
      if (err instanceof ApiError) setFields(err.fields);
      setBusy(false);
    }
  };

  return (
    <Modal title={staff ? `Edit ${staff.name}` : 'Add staff'} onClose={onClose}>
      <form className="stack" onSubmit={submit} style={{ marginTop: 12 }}>
        {error && <div className="alert error">{error}</div>}
        <Field label="Name" htmlFor="sname" error={fields.name}>
          <input id="sname" className="input" required minLength={2} maxLength={80} value={name} onChange={(e) => setName(e.target.value)} autoFocus />
        </Field>
        {!staff && (
          <Field label="Work email" htmlFor="semail" hint="They sign in with this." error={fields.email}>
            <input id="semail" className="input" type="email" required value={email} onChange={(e) => setEmail(e.target.value)} />
          </Field>
        )}
        {!staff && (
          <Field label="Password" htmlFor="spw" hint={`Leave empty for a random one. Otherwise at least ${meta.easyLogin ? 4 : 12} characters.`} error={fields.password}>
            <input id="spw" className="input" type="text" autoComplete="off" value={password} onChange={(e) => setPassword(e.target.value)} />
          </Field>
        )}
        <Field label="Role" htmlFor="srole" hint={self ? "You can't change your own role." : ROLE_HELP[role]} error={fields.role}>
          <select id="srole" className="input" value={role} disabled={self} onChange={(e) => setRole(e.target.value)}>
            {meta.roles.map((r) => (
              <option key={r.id} value={r.id}>
                {r.label}
              </option>
            ))}
          </select>
        </Field>
        <div className="actions" style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
          <button type="button" className="btn" onClick={onClose} disabled={busy}>
            Cancel
          </button>
          <button className="btn primary" disabled={busy}>
            {busy ? 'Saving…' : staff ? 'Save' : 'Add'}
          </button>
        </div>
      </form>
    </Modal>
  );
}

function ResetPassword({ staff, easy, onClose, onDone }: { staff: StaffMember; easy: boolean; onClose: () => void; onDone: (password: string) => void }) {
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const r = await api.resetStaffPassword(staff.id, password || undefined);
      onDone(r.temporaryPassword);
    } catch (err) {
      setError(errorText(err));
      setBusy(false);
    }
  };
  return (
    <Modal title={`Reset ${staff.name}'s password`} onClose={busy ? () => undefined : onClose}>
      <form className="stack" onSubmit={submit} style={{ marginTop: 12 }}>
        <p className="muted" style={{ margin: 0 }}>They are signed out everywhere.</p>
        {error && <div className="alert error">{error}</div>}
        <Field label="New password" htmlFor="rpw" hint={`Leave empty for a random one. Otherwise at least ${easy ? 4 : 12} characters.`}>
          <input id="rpw" className="input" type="text" autoComplete="off" value={password} onChange={(e) => setPassword(e.target.value)} autoFocus />
        </Field>
        <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10 }}>
          <button type="button" className="btn" onClick={onClose} disabled={busy}>
            Cancel
          </button>
          <button className="btn primary" disabled={busy}>
            {busy ? 'Saving…' : 'Reset password'}
          </button>
        </div>
      </form>
    </Modal>
  );
}

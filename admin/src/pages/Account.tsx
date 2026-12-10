import { useState, type FormEvent } from 'react';
import { api, ApiError } from '../api';
import { Field, PageHead, errorText, useApp, useToast } from '../ui';

export function Account() {
  const { me, meta } = useApp();
  const minLen = meta.easyLogin ? 4 : 12;
  const toast = useToast();
  const [current, setCurrent] = useState('');
  const [next, setNext] = useState('');
  const [again, setAgain] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [fields, setFields] = useState<Record<string, string>>({});

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setFields({});
    if (next !== again) return setFields({ again: "The two passwords don't match." });
    setBusy(true);
    try {
      await api.changeOwnPassword(current, next);
      setCurrent('');
      setNext('');
      setAgain('');
      toast('Password changed. Your other sessions were signed out.');
    } catch (err) {
      setError(errorText(err));
      if (err instanceof ApiError) setFields(err.fields);
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <PageHead title="My account" />
      <div className="grid grid-2" style={{ alignItems: 'start' }}>
        <div className="card stack">
          <h2>You</h2>
          <dl style={{ margin: 0, display: 'grid', gridTemplateColumns: 'auto 1fr', gap: '8px 16px' }}>
            <dt className="muted">Name</dt>
            <dd style={{ margin: 0 }}>{me.name}</dd>
            <dt className="muted">Email</dt>
            <dd style={{ margin: 0 }}>{me.email}</dd>
            <dt className="muted">Role</dt>
            <dd style={{ margin: 0 }}>{me.roleLabel}</dd>
          </dl>
          <p className="small muted" style={{ margin: 0 }}>
            A super admin can change your name or role{meta.easyLogin ? '.' : '. If you lose your phone, ask them to reset your 2-step verification.'}
          </p>
        </div>

        <form className="card stack" onSubmit={submit}>
          <h2>Change password</h2>
          {error && <div className="alert error">{error}</div>}
          <input type="email" autoComplete="username" value={me.email} readOnly hidden />
          <Field label="Current password" htmlFor="cur" error={fields.currentPassword}>
            <input id="cur" className="input" type="password" autoComplete="current-password" required value={current} onChange={(e) => setCurrent(e.target.value)} />
          </Field>
          <Field label="New password" htmlFor="new" hint={`At least ${minLen} characters.`} error={fields.newPassword}>
            <input id="new" className="input" type="password" autoComplete="new-password" required minLength={minLen} value={next} onChange={(e) => setNext(e.target.value)} />
          </Field>
          <Field label="Type it again" htmlFor="again" error={fields.again}>
            <input id="again" className="input" type="password" autoComplete="new-password" required value={again} onChange={(e) => setAgain(e.target.value)} />
          </Field>
          <button className="btn primary" disabled={busy}>
            {busy ? 'Saving…' : 'Change password'}
          </button>
        </form>
      </div>
    </>
  );
}

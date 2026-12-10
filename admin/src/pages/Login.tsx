import QRCode from 'qrcode';
import { useEffect, useState, type FormEvent } from 'react';
import { api, ApiError, session } from '../api';
import type { LoginStep, Me } from '../types';
import { Field, errorText } from '../ui';

type Stage = 'credentials' | LoginStep['next'];

/**
 * Staff sign-in: email and password, then (first time) a new password,
 * then a 6-digit code from an authenticator app. First-timers scan a QR code
 * to add Cyber Potter to the app.
 */
export function Login({ onSignedIn, notice }: { onSignedIn: (me: Me) => void; notice?: string | null }) {
  const [stage, setStage] = useState<Stage>('credentials');
  const [step, setStep] = useState<LoginStep | null>(null);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [code, setCode] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [fieldErr, setFieldErr] = useState<Record<string, string>>({});
  const [qr, setQr] = useState<string | null>(null);
  const [showKey, setShowKey] = useState(false);

  useEffect(() => {
    if (!step?.setup) return setQr(null);
    QRCode.toDataURL(step.setup.otpauthUri, { margin: 1, width: 368, errorCorrectionLevel: 'M' })
      .then(setQr)
      .catch(() => setQr(null));
  }, [step]);

  const advance = (s: LoginStep) => {
    setStep(s);
    setStage(s.next);
    setCode('');
    setError(null);
    setFieldErr({});
  };

  const restart = (message?: string) => {
    setStage('credentials');
    setStep(null);
    setPassword('');
    setNewPassword('');
    setConfirm('');
    setCode('');
    setError(message ?? null);
  };

  async function run(fn: () => Promise<void>) {
    setBusy(true);
    setError(null);
    setFieldErr({});
    try {
      await fn();
    } catch (e) {
      if (e instanceof ApiError && e.code === 'LOGIN_EXPIRED') restart(e.message);
      else {
        setError(errorText(e));
        if (e instanceof ApiError) setFieldErr(e.fields);
      }
    } finally {
      setBusy(false);
    }
  }

  const submitCredentials = (e: FormEvent) => {
    e.preventDefault();
    void run(async () => {
      const r = await api.login(email.trim(), password);
      // With easy sign-in (development) the password alone signs you in.
      if ('token' in r) {
        session.set(r.token);
        onSignedIn(r.admin);
      } else advance(r);
    });
  };

  const submitPassword = (e: FormEvent) => {
    e.preventDefault();
    if (newPassword !== confirm) {
      setFieldErr({ confirm: "The two passwords don't match." });
      return;
    }
    void run(async () => advance(await api.setPassword(step!.ticket, newPassword)));
  };

  const submitCode = (e: FormEvent) => {
    e.preventDefault();
    void run(async () => {
      const r = await api.verifyCode(step!.ticket, code.replace(/\s/g, ''));
      session.set(r.token);
      onSignedIn(r.admin);
    });
  };

  const stepIndex = { credentials: 0, change_password: 1, setup_2fa: 2, verify_2fa: 2 }[stage];

  return (
    <div className="login">
      <div className="card">
        <div className="brand">
          <img src="/admin/icon.svg" alt="" />
          <div>
            <b>Cyber Potter</b>
            <span>Staff admin panel</span>
          </div>
        </div>
        <div className="steps" aria-hidden="true">
          {[0, 1, 2].map((i) => (
            <span key={i} className={i <= stepIndex ? 'on' : ''} />
          ))}
        </div>

        {notice && stage === 'credentials' && !error && <div className="alert info" style={{ marginBottom: 14 }}>{notice}</div>}
        {error && (
          <div className="alert error" role="alert" style={{ marginBottom: 14 }}>
            {error}
          </div>
        )}

        {stage === 'credentials' && (
          <form className="stack" onSubmit={submitCredentials}>
            <h2>Sign in</h2>
            <Field label="Work email" htmlFor="email" error={fieldErr.email}>
              <input id="email" className="input" type="email" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} autoFocus />
            </Field>
            <Field label="Password" htmlFor="pw" error={fieldErr.password}>
              <input id="pw" className="input" type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} />
            </Field>
            <button className="btn primary block" disabled={busy}>
              {busy ? 'Checking…' : 'Continue'}
            </button>
            <p className="small muted" style={{ margin: 0 }}>
              Forgot your password or lost your phone? Ask a super admin to reset it.
            </p>
          </form>
        )}

        {stage === 'change_password' && (
          <form className="stack" onSubmit={submitPassword}>
            <h2>Choose your own password</h2>
            <p className="muted small" style={{ margin: 0 }}>
              You signed in with a temporary password. Choose a new one that only you know.
            </p>
            <input type="email" autoComplete="username" value={step?.email ?? ''} readOnly hidden />
            <Field label="New password" htmlFor="npw" hint="At least 12 characters. A short phrase is easiest to remember." error={fieldErr.newPassword}>
              <input id="npw" className="input" type="password" autoComplete="new-password" required minLength={12} value={newPassword} onChange={(e) => setNewPassword(e.target.value)} autoFocus />
            </Field>
            <Field label="Type it again" htmlFor="cpw" error={fieldErr.confirm}>
              <input id="cpw" className="input" type="password" autoComplete="new-password" required value={confirm} onChange={(e) => setConfirm(e.target.value)} />
            </Field>
            <button className="btn primary block" disabled={busy}>
              {busy ? 'Saving…' : 'Save password'}
            </button>
          </form>
        )}

        {stage === 'setup_2fa' && step?.setup && (
          <form className="stack" onSubmit={submitCode}>
            <h2>Turn on 2-step verification</h2>
            <p className="muted small" style={{ margin: 0 }}>
              Open an authenticator app on your phone (Google Authenticator, Microsoft Authenticator or similar), tap <b>+</b> and scan this code.
            </p>
            <div className="qr">{qr ? <img src={qr} alt="QR code to add Cyber Potter to your authenticator app" /> : <div className="spinner" />}</div>
            {showKey ? (
              <div>
                <div className="small muted" style={{ marginBottom: 6 }}>
                  Can't scan? Enter this key in the app instead (account: {step.email}):
                </div>
                <div className="secret">{step.setup.secret.replace(/(.{4})/g, '$1 ').trim()}</div>
              </div>
            ) : (
              <button type="button" className="btn ghost sm" onClick={() => setShowKey(true)}>
                Can't scan? Show the key
              </button>
            )}
            <CodeField code={code} setCode={setCode} error={fieldErr.code} label="Then enter the 6-digit code it shows" />
            <button className="btn primary block" disabled={busy || code.replace(/\s/g, '').length < 6}>
              {busy ? 'Checking…' : 'Turn on and sign in'}
            </button>
          </form>
        )}

        {stage === 'verify_2fa' && (
          <form className="stack" onSubmit={submitCode}>
            <h2>Enter your code</h2>
            <p className="muted small" style={{ margin: 0 }}>
              Open your authenticator app and enter the 6-digit code for Cyber Potter.
            </p>
            <CodeField code={code} setCode={setCode} error={fieldErr.code} label="6-digit code" />
            <button className="btn primary block" disabled={busy || code.replace(/\s/g, '').length < 6}>
              {busy ? 'Checking…' : 'Sign in'}
            </button>
            <button type="button" className="btn ghost block" onClick={() => restart()}>
              Use a different account
            </button>
          </form>
        )}
      </div>
    </div>
  );
}

function CodeField({ code, setCode, error, label }: { code: string; setCode: (v: string) => void; error?: string; label: string }) {
  return (
    <Field label={label} htmlFor="code" error={error}>
      <input
        id="code"
        className="input code"
        inputMode="numeric"
        autoComplete="one-time-code"
        pattern="[0-9 ]*"
        maxLength={7}
        required
        value={code}
        onChange={(e) => setCode(e.target.value.replace(/[^0-9 ]/g, ''))}
        autoFocus
      />
    </Field>
  );
}

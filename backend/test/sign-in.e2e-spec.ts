import { makeApp, newPhone, signIn, type TestApp } from './helpers';

let t: TestApp;
beforeEach(async () => {
  t = await makeApp();
});
afterEach(() => t.close());

const bearer = (token: string) => ({ Authorization: `Bearer ${token}` });

describe('registration: name + mobile + OTP + institute', () => {
  it('registers a new user and completes setup', async () => {
    const device = await t
      .http()
      .post('/v1/devices')
      .send({ platform: 'android', appVersion: '1.0.0' })
      .expect(200);
    const phone = newPhone();

    const req = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone: `+91 ${phone}` })
      .expect(200);
    expect(req.body).toMatchObject({
      expiresInSec: 300,
      resendInSec: 30,
      codeLength: 6,
    });
    expect(req.body.phoneMasked).toBe(
      `+91 ${phone.slice(0, 2)}••• ••${phone.slice(7)}`,
    );
    expect(t.sms.sent.at(-1)).toMatchObject({
      to: phone,
      template: 'otp',
      vars: { otp: req.body.devCode },
    });

    // A bad name is rejected before the code is checked, so no try is used up.
    const noName = await t
      .http()
      .post('/v1/auth/otp/verify')
      .send({ phone, code: req.body.devCode, name: ' ' })
      .expect(400);
    expect(noName.body.error).toMatchObject({
      code: 'VALIDATION',
      message: 'Enter your name.',
    });

    const wrong = await t
      .http()
      .post('/v1/auth/otp/verify')
      .send({ phone, code: '000000', name: 'Priya' });
    if (req.body.devCode !== '000000') {
      expect(wrong.status).toBe(400);
      expect(wrong.body.error.message).toBe(
        "That code doesn't match. Check it and try again (4 tries left).",
      );
    }

    const ok = await t
      .http()
      .post('/v1/auth/otp/verify')
      .send({
        phone,
        code: req.body.devCode,
        name: '  Priya   Sharma ',
        deviceId: device.body.deviceId,
      })
      .expect(200);
    expect(ok.body.isNewUser).toBe(true);
    expect(ok.body.accessTokenExpiresInSec).toBe(900);
    expect(ok.body.user).toMatchObject({
      name: 'Priya Sharma',
      setupComplete: false,
      institute: null,
    });

    const auth = bearer(ok.body.accessToken);
    await t
      .http()
      .patch('/v1/me')
      .set(auth)
      .send({
        language: 'hi',
        userType: 'student',
        ageBand: 'a19to25',
        notifFrequency: 'weekly',
        seniorMode: true,
      })
      .expect(200);

    // Institute: suggestions (demo list here, Google Places when a key is set), then pick one.
    const sug = await t
      .http()
      .get('/v1/institutes/suggest')
      .query({ q: 'dps', category: 'school' })
      .set(auth)
      .expect(200);
    expect(sug.body.source).toBe('demo');
    expect(sug.body.suggestions).toHaveLength(3);
    const pick = sug.body.suggestions.find(
      (s: { city: string }) => s.city === 'New Delhi',
    );

    const me = await t
      .http()
      .put('/v1/me/institute')
      .set(auth)
      .send({ category: 'school', placeId: pick.placeId })
      .expect(200);
    expect(me.body.institute).toMatchObject({
      name: 'Delhi Public School, R.K. Puram',
      city: 'New Delhi',
      custom: false,
    });
    expect(me.body).toMatchObject({
      setupComplete: true,
      language: 'hi',
      seniorMode: true,
    });

    const again = await t.http().get('/v1/me').set(auth).expect(200);
    expect(again.body.institute.name).toBe('Delhi Public School, R.K. Puram');
  });

  it('stores Indian-script names and emoji avatars', async () => {
    const s = await signIn(t, newPhone(), 'प्रिया शर्मा');
    expect(s.user.name).toBe('प्रिया शर्मा');
    const me = await t
      .http()
      .patch('/v1/me')
      .set(bearer(s.accessToken))
      .send({ avatar: '🦉', name: 'பிரியா' })
      .expect(200);
    expect(me.body).toMatchObject({ avatar: '🦉', name: 'பிரியா' });
  });

  it('keeps the name of a returning user', async () => {
    const first = await signIn(t, newPhone(), 'Anil Kumar');
    t.clock.advance(31);
    const second = await signIn(t, first.phone, 'Someone Else');
    expect(second.isNewUser).toBe(false);
    expect(second.user.name).toBe('Anil Kumar');
    expect(second.user.id).toBe(first.user.id);
  });

  it('saves a typed institute name and rejects stale picks', async () => {
    const { accessToken } = await signIn(t);
    const auth = bearer(accessToken);
    const typed = await t
      .http()
      .put('/v1/me/institute')
      .set(auth)
      .send({
        category: 'coaching',
        name: ' Sharma  Tutorials ',
        city: 'Patna',
      })
      .expect(200);
    expect(typed.body.institute).toMatchObject({
      name: 'Sharma Tutorials',
      city: 'Patna',
      custom: true,
      placeId: null,
    });

    const stale = await t
      .http()
      .put('/v1/me/institute')
      .set(auth)
      .send({ category: 'school', placeId: 'nope' })
      .expect(400);
    expect(stale.body.error.code).toBe('SUGGESTION_EXPIRED');
    const empty = await t
      .http()
      .put('/v1/me/institute')
      .set(auth)
      .send({ category: 'school' })
      .expect(400);
    expect(empty.body.error.message).toBe("Enter your institute's name.");
  });

  it('rejects numbers that are not Indian mobiles, with the app wording', async () => {
    const res = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone: '12345' })
      .expect(400);
    expect(res.body.error.message).toBe(
      'That number looks too short. Indian mobile numbers have 10 digits.',
    );
    const bad = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone: '5876543210' })
      .expect(400);
    expect(bad.body.error.message).toContain('start with 6, 7, 8 or 9');
  });

  it('rejects unknown fields', async () => {
    const { accessToken } = await signIn(t);
    const res = await t
      .http()
      .patch('/v1/me')
      .set(bearer(accessToken))
      .send({ role: 'admin' })
      .expect(400);
    expect(res.body.error.code).toBe('VALIDATION');
  });
});

describe('OTP rules (same as the app demo)', () => {
  it('waits 30 s between sends, and a new code replaces the old one', async () => {
    const phone = newPhone();
    const first = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone })
      .expect(200);
    const tooSoon = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone })
      .expect(429);
    expect(tooSoon.body.error.message).toBe(
      'Please wait 30 seconds before asking for a new code.',
    );
    expect(tooSoon.headers['retry-after']).toBe('30');

    t.clock.advance(31);
    const second = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone })
      .expect(200);
    if (first.body.devCode !== second.body.devCode) {
      await t
        .http()
        .post('/v1/auth/otp/verify')
        .send({ phone, code: first.body.devCode, name: 'Priya' })
        .expect(400);
    }
    await t
      .http()
      .post('/v1/auth/otp/verify')
      .send({ phone, code: second.body.devCode, name: 'Priya' })
      .expect(200);
  });

  it('allows 4 sends per 15 minutes per number', async () => {
    const phone = newPhone();
    for (let i = 0; i < 4; i++) {
      await t.http().post('/v1/auth/otp/request').send({ phone }).expect(200);
      t.clock.advance(31);
    }
    const res = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone })
      .expect(429);
    expect(res.body.error.message).toBe(
      "You've asked for a lot of codes. Please wait 15 minutes and try again.",
    );
    t.clock.advance(15 * 60);
    await t.http().post('/v1/auth/otp/request').send({ phone }).expect(200);
  });

  it('expires codes after 5 minutes', async () => {
    const phone = newPhone();
    const req = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone })
      .expect(200);
    t.clock.advance(5 * 60 + 1);
    const res = await t
      .http()
      .post('/v1/auth/otp/verify')
      .send({ phone, code: req.body.devCode, name: 'Priya' })
      .expect(400);
    expect(res.body.error.code).toBe('OTP_EXPIRED');
  });

  it('locks the code after 5 wrong tries', async () => {
    const phone = newPhone();
    const req = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone })
      .expect(200);
    const wrong = req.body.devCode === '111111' ? '222222' : '111111';
    const messages: string[] = [];
    for (let i = 0; i < 5; i++) {
      const r = await t
        .http()
        .post('/v1/auth/otp/verify')
        .send({ phone, code: wrong, name: 'Priya' })
        .expect(400);
      messages.push(r.body.error.message);
    }
    expect(messages[3]).toContain('(1 try left)');
    expect(messages[4]).toBe('Too many wrong tries. Ask for a new code.');
    const right = await t
      .http()
      .post('/v1/auth/otp/verify')
      .send({ phone, code: req.body.devCode, name: 'Priya' })
      .expect(400);
    expect(right.body.error.code).toBe('OTP_LOCKED');
  });

  it('works only once', async () => {
    const phone = newPhone();
    const req = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone })
      .expect(200);
    const body = { phone, code: req.body.devCode, name: 'Priya' };
    await t.http().post('/v1/auth/otp/verify').send(body).expect(200);
    const again = await t
      .http()
      .post('/v1/auth/otp/verify')
      .send(body)
      .expect(400);
    expect(again.body.error.message).toBe('Ask for a code first.');
  });
});

describe('sessions', () => {
  it('rotates refresh tokens and signs the device out if an old one is reused', async () => {
    const s = await signIn(t);
    const next = await t
      .http()
      .post('/v1/auth/refresh')
      .send({ refreshToken: s.refreshToken })
      .expect(200);
    expect(next.body.refreshToken).not.toBe(s.refreshToken);
    await t.http().get('/v1/me').set(bearer(next.body.accessToken)).expect(200);

    // Replaying the old token means it was copied: the whole session ends.
    const reuse = await t
      .http()
      .post('/v1/auth/refresh')
      .send({ refreshToken: s.refreshToken })
      .expect(401);
    expect(reuse.body.error.message).toContain('For your safety');
    await t
      .http()
      .post('/v1/auth/refresh')
      .send({ refreshToken: next.body.refreshToken })
      .expect(401);
    await t.http().get('/v1/me').set(bearer(next.body.accessToken)).expect(401);
  });

  it('signs out', async () => {
    const s = await signIn(t);
    await t
      .http()
      .post('/v1/auth/logout')
      .set(bearer(s.accessToken))
      .expect(204);
    await t.http().get('/v1/me').set(bearer(s.accessToken)).expect(401);
  });

  it('needs a token for /v1/me', async () => {
    const res = await t.http().get('/v1/me').expect(401);
    expect(res.body.error.message).toBe('Please sign in to continue.');
    await t.http().get('/v1/me').set(bearer('not-a-jwt')).expect(401);
  });
});

describe('privacy: export and deletion', () => {
  it('exports everything, then deletes the account and signs out every device', async () => {
    const phone = newPhone();
    const a = await signIn(t, phone, 'Meera Iyer');
    t.clock.advance(31);
    const b = await signIn(t, phone, 'Meera Iyer');

    const exp = await t
      .http()
      .get('/v1/me/export')
      .set(bearer(a.accessToken))
      .expect(200);
    expect(exp.body.profile).toMatchObject({
      name: 'Meera Iyer',
      phone: `+91 ${phone}`,
    });
    expect(exp.body.signIns).toHaveLength(2);

    await t.http().delete('/v1/me').set(bearer(a.accessToken)).expect(204);
    await t.http().get('/v1/me').set(bearer(a.accessToken)).expect(401);
    await t.http().get('/v1/me').set(bearer(b.accessToken)).expect(401);
    await t
      .http()
      .post('/v1/auth/refresh')
      .send({ refreshToken: b.refreshToken })
      .expect(401);

    // The same number can register again as a brand-new account.
    t.clock.advance(31);
    const fresh = await signIn(t, phone, 'Meera Iyer');
    expect(fresh.isNewUser).toBe(true);
    expect(fresh.user.id).not.toBe(a.user.id);
  });
});

describe('guardian consent for under-18s', () => {
  it('confirms consent with a code sent to the guardian', async () => {
    const child = await signIn(t, newPhone(), 'Rohan Das');
    const auth = bearer(child.accessToken);
    const me = await t
      .http()
      .patch('/v1/me')
      .set(auth)
      .send({ ageBand: 'a14to15' })
      .expect(200);
    expect(me.body.guardianConsent).toEqual({
      required: true,
      status: 'none',
      guardianPhone: null,
      confirmedAt: null,
    });

    const own = await t
      .http()
      .post('/v1/me/guardian-consent')
      .set(auth)
      .send({ guardianPhone: child.phone })
      .expect(400);
    expect(own.body.error.code).toBe('GUARDIAN_SAME_PHONE');

    const guardian = newPhone();
    const start = await t
      .http()
      .post('/v1/me/guardian-consent')
      .set(auth)
      .send({ guardianPhone: guardian })
      .expect(200);
    expect(t.sms.sent.at(-1)).toMatchObject({
      to: guardian,
      template: 'guardian_consent',
      vars: { name: 'Rohan Das' },
    });

    const done = await t
      .http()
      .post('/v1/me/guardian-consent/confirm')
      .set(auth)
      .send({ code: start.body.devCode })
      .expect(200);
    expect(done.body.guardianConsent).toMatchObject({
      required: true,
      status: 'confirmed',
    });
    expect(done.body.guardianConsent.guardianPhone).toBe(
      start.body.guardianPhoneMasked,
    );

    const withdrawn = await t
      .http()
      .delete('/v1/me/guardian-consent')
      .set(auth)
      .expect(200);
    expect(withdrawn.body.guardianConsent).toMatchObject({
      status: 'withdrawn',
      guardianPhone: null,
    });
  });
});

describe('health', () => {
  it('reports ready when the database answers', async () => {
    await t.http().get('/health/ready').expect(200, { status: 'ok' });
  });
});

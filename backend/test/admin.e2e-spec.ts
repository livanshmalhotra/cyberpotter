import { randomBytes } from 'node:crypto';
import { PrismaService } from '../src/common/prisma.service';
import { hashPassword } from '../src/common/password';
import { totpCode, totpStep } from '../src/common/totp';
import { makeApp, signIn, type TestApp } from './helpers';

let t: TestApp;
beforeEach(async () => {
  t = await makeApp();
});
afterEach(() => t.close());

const bearer = (token: string) => ({ Authorization: `Bearer ${token}` });
const NEW_PASSWORD = 'Monsoon-Kettle-42!';

async function newStaff(role: string) {
  const email = `staff-${randomBytes(4).toString('hex')}@example.org`;
  const prisma = t.app.get(PrismaService);
  await prisma.admin.create({
    data: {
      email,
      name: `Test ${role}`,
      role,
      passwordHash: await hashPassword('Temp-pass-1234'),
      mustChangePassword: true,
    },
  });
  return email;
}

/** The whole first sign-in: password, new password, authenticator setup. */
async function staffSignIn(role = 'super') {
  const email = await newStaff(role);
  const step1 = await t
    .http()
    .post('/v1/admin/auth/login')
    .send({ email: email.toUpperCase(), password: 'Temp-pass-1234' })
    .expect(200);
  expect(step1.body.next).toBe('change_password');

  const step2 = await t
    .http()
    .post('/v1/admin/auth/password')
    .send({ ticket: step1.body.ticket, newPassword: NEW_PASSWORD })
    .expect(200);
  expect(step2.body.next).toBe('setup_2fa');
  const secret = step2.body.setup.secret as string;
  expect(step2.body.setup.otpauthUri).toContain(`secret=${secret}`);

  const code = totpCode(secret, totpStep(t.clock.now().getTime()));
  const done = await t
    .http()
    .post('/v1/admin/auth/2fa')
    .send({ ticket: step2.body.ticket, code })
    .expect(200);
  expect(done.body.token).toMatch(/^cpa_/);
  return {
    email,
    secret,
    token: done.body.token as string,
    admin: done.body.admin,
  };
}

const sampleContent = (over: Record<string, unknown> = {}) => ({
  type: 'alert',
  categoryId: 'upi',
  severity: 'urgent',
  audience: { all: true },
  keywords: ['upi', 'refund'],
  status: 'published',
  text: {
    en: {
      title: 'Fake refund requests on UPI',
      summary: 'Nobody needs your PIN to send you money.',
      sections: [
        {
          heading: "What's happening",
          body: 'Scammers send collect requests.',
          tone: 'normal',
        },
        {
          heading: 'What to do',
          bullets: ['Decline the request'],
          tone: 'action',
        },
      ],
    },
  },
  ...over,
});

describe('staff sign-in', () => {
  it('needs a new password and an authenticator code, then the code each time', async () => {
    const s = await staffSignIn('content');
    expect(s.admin).toMatchObject({
      role: 'content',
      roleLabel: 'Content manager',
    });
    expect(s.admin.permissions).toContain('content.write');
    expect(s.admin.permissions).not.toContain('admins.manage');

    const me = await t
      .http()
      .get('/v1/admin/me')
      .set(bearer(s.token))
      .expect(200);
    expect(me.body.email).toBe(s.email);

    // Second sign-in: password, then code. The same code can't be used twice.
    t.clock.advance(5);
    const again = await t
      .http()
      .post('/v1/admin/auth/login')
      .send({ email: s.email, password: NEW_PASSWORD })
      .expect(200);
    expect(again.body.next).toBe('verify_2fa');
    expect(again.body.setup).toBeUndefined();
    const sameCode = totpCode(s.secret, totpStep(t.clock.now().getTime()));
    const replay = await t
      .http()
      .post('/v1/admin/auth/2fa')
      .send({ ticket: again.body.ticket, code: sameCode })
      .expect(400);
    expect(replay.body.error.code).toBe('BAD_CODE');
    t.clock.advance(30);
    const fresh = totpCode(s.secret, totpStep(t.clock.now().getTime()));
    await t
      .http()
      .post('/v1/admin/auth/2fa')
      .send({ ticket: again.body.ticket, code: fresh })
      .expect(200);

    // Sign out ends that session at once.
    await t
      .http()
      .post('/v1/admin/auth/logout')
      .set(bearer(s.token))
      .expect(204);
    await t.http().get('/v1/admin/me').set(bearer(s.token)).expect(401);
  });

  it('refuses wrong passwords the same way for unknown emails, and rate-limits', async () => {
    const email = await newStaff('content');
    const wrong = await t
      .http()
      .post('/v1/admin/auth/login')
      .send({ email, password: 'not-it-at-all' })
      .expect(401);
    const unknown = await t
      .http()
      .post('/v1/admin/auth/login')
      .send({ email: 'nobody@example.org', password: 'not-it-at-all' })
      .expect(401);
    expect(wrong.body.error).toEqual(unknown.body.error);
    for (let i = 0; i < 7; i++)
      await t
        .http()
        .post('/v1/admin/auth/login')
        .send({ email, password: 'nope-nope' });
    const limited = await t
      .http()
      .post('/v1/admin/auth/login')
      .send({ email, password: 'Temp-pass-1234' })
      .expect(429);
    expect(limited.body.error.code).toBe('RATE_LIMITED');
  });

  it('rejects weak new passwords and app user tokens', async () => {
    const email = await newStaff('analytics');
    const step1 = await t
      .http()
      .post('/v1/admin/auth/login')
      .send({ email, password: 'Temp-pass-1234' })
      .expect(200);
    const weak = await t
      .http()
      .post('/v1/admin/auth/password')
      .send({ ticket: step1.body.ticket, newPassword: 'short' })
      .expect(400);
    expect(weak.body.error.fields.newPassword).toBeDefined();

    const user = await signIn(t);
    const res = await t
      .http()
      .get('/v1/admin/me')
      .set(bearer(user.accessToken))
      .expect(401);
    expect(res.body.error.code).toBe('ADMIN_UNAUTHORIZED');
  });
});

describe('roles', () => {
  it('checks permissions on every route', async () => {
    const viewer = await staffSignIn('analytics');
    await t
      .http()
      .get('/v1/admin/analytics')
      .set(bearer(viewer.token))
      .expect(200);
    await t
      .http()
      .get('/v1/admin/content')
      .set(bearer(viewer.token))
      .expect(200);
    const denied = await t
      .http()
      .post('/v1/admin/content')
      .set(bearer(viewer.token))
      .send(sampleContent())
      .expect(403);
    expect(denied.body.error.code).toBe('FORBIDDEN');
    await t.http().get('/v1/admin/users').set(bearer(viewer.token)).expect(403);
    await t
      .http()
      .get('/v1/admin/admins')
      .set(bearer(viewer.token))
      .expect(403);
    await t.http().get('/v1/admin/audit').set(bearer(viewer.token)).expect(403);
  });

  it('lets a super admin add staff, and keeps one super admin', async () => {
    const boss = await staffSignIn('super');
    const made = await t
      .http()
      .post('/v1/admin/admins')
      .set(bearer(boss.token))
      .send({
        email: `new-${Date.now()}@example.org`,
        name: 'Asha',
        role: 'content',
      })
      .expect(201);
    expect(made.body.temporaryPassword).toMatch(
      /^[\w]{4}-[\w]{4}-[\w]{4}-[\w]{4}$/,
    );
    expect(made.body.admin).toMatchObject({
      mustChangePassword: true,
      twoStepOn: false,
    });

    const login = await t
      .http()
      .post('/v1/admin/auth/login')
      .send({
        email: made.body.admin.email,
        password: made.body.temporaryPassword,
      })
      .expect(200);
    expect(login.body.next).toBe('change_password');

    const self = await t
      .http()
      .patch(`/v1/admin/admins/${boss.admin.id}`)
      .set(bearer(boss.token))
      .send({ role: 'content' })
      .expect(409);
    expect(self.body.error.code).toBe('SELF_CHANGE');

    await t
      .http()
      .patch(`/v1/admin/admins/${made.body.admin.id}`)
      .set(bearer(boss.token))
      .send({ status: 'disabled' })
      .expect(200);
    const off = await t
      .http()
      .post('/v1/admin/auth/login')
      .send({
        email: made.body.admin.email,
        password: made.body.temporaryPassword,
      })
      .expect(403);
    expect(off.body.error.code).toBe('ADMIN_DISABLED');

    const audit = await t
      .http()
      .get('/v1/admin/audit')
      .query({ targetId: made.body.admin.id })
      .set(bearer(boss.token))
      .expect(200);
    expect(audit.body.items.map((a: { action: string }) => a.action)).toEqual([
      'admin.update',
      'admin.create',
    ]);
  });
});

describe('content', () => {
  it('publishes to the app with targeting, schedules and withdraws', async () => {
    const editor = await staffSignIn('content');
    const marker = `marker-${randomBytes(3).toString('hex')}`;

    // Incomplete content is refused with every problem named.
    const bad = await t
      .http()
      .post('/v1/admin/content')
      .set(bearer(editor.token))
      .send({
        type: 'alert',
        audience: { all: false },
        text: { en: { title: '' } },
      })
      .expect(400);
    expect(Object.keys(bad.body.error.fields)).toEqual(
      expect.arrayContaining([
        'categoryId',
        'audience',
        'text.en.title',
        'text.en.summary',
      ]),
    );

    // For students aged 14–15 only.
    const targeted = await t
      .http()
      .post('/v1/admin/content')
      .set(bearer(editor.token))
      .send(
        sampleContent({
          keywords: [marker],
          audience: {
            all: false,
            userTypes: ['student'],
            ageBands: ['a14to15'],
          },
        }),
      )
      .expect(201);
    expect(targeted.body).toMatchObject({ status: 'published', live: true });
    const id = targeted.body.id as string;
    expect(id).toMatch(/^a_/);

    const guestFeed = await t.http().get('/v1/content').expect(200);
    expect(guestFeed.body.items.some((i: { id: string }) => i.id === id)).toBe(
      false,
    );

    const student = await signIn(t);
    await t
      .http()
      .patch('/v1/me')
      .set(bearer(student.accessToken))
      .send({ userType: 'student', ageBand: 'a14to15' })
      .expect(200);
    const feed = await t
      .http()
      .get('/v1/content')
      .set(bearer(student.accessToken))
      .expect(200);
    expect(
      feed.body.items.find((i: { id: string }) => i.id === id),
    ).toMatchObject({
      type: 'alert',
      severity: 'urgent',
      text: { en: { title: 'Fake refund requests on UPI' } },
    });

    // Unchanged feed: 304 with the ETag.
    const etag = feed.headers.etag;
    expect(etag).toBeTruthy();
    await t
      .http()
      .get('/v1/content')
      .set(bearer(student.accessToken))
      .set('If-None-Match', etag)
      .expect(304);

    // Withdrawn: gone from the feed.
    await t
      .http()
      .post(`/v1/admin/content/${id}/withdraw`)
      .set(bearer(editor.token))
      .expect(200);
    const after = await t
      .http()
      .get('/v1/content')
      .set(bearer(student.accessToken))
      .expect(200);
    expect(after.body.items.some((i: { id: string }) => i.id === id)).toBe(
      false,
    );

    // Scheduled: appears on its own once the time comes.
    const at = new Date(t.clock.now().getTime() + 10 * 60_000).toISOString();
    const sched = await t
      .http()
      .post(`/v1/admin/content/${id}/publish`)
      .set(bearer(editor.token))
      .send({ at })
      .expect(200);
    expect(sched.body).toMatchObject({ status: 'scheduled', live: false });
    const early = await t
      .http()
      .get('/v1/content')
      .set(bearer(student.accessToken));
    expect(early.body.items.some((i: { id: string }) => i.id === id)).toBe(
      false,
    );
    t.clock.advance(11 * 60);
    const later = await t
      .http()
      .get('/v1/content')
      .set(bearer(student.accessToken));
    expect(
      later.body.items.find((i: { id: string }) => i.id === id)?.status,
    ).toBe('published');

    // Live items can't be deleted; withdrawn ones can.
    await t
      .http()
      .delete(`/v1/admin/content/${id}`)
      .set(bearer(editor.token))
      .expect(409);
    await t
      .http()
      .post(`/v1/admin/content/${id}/withdraw`)
      .set(bearer(editor.token))
      .expect(200);
    await t
      .http()
      .delete(`/v1/admin/content/${id}`)
      .set(bearer(editor.token))
      .expect(204);
    await t
      .http()
      .get(`/v1/admin/content/${id}`)
      .set(bearer(editor.token))
      .expect(404);
  });

  it('sends guests only the title and summary of sign-in-only items', async () => {
    const editor = await staffSignIn('content');
    const made = await t
      .http()
      .post('/v1/admin/content')
      .set(bearer(editor.token))
      .send(
        sampleContent({
          type: 'article',
          severity: 'info',
          requiresLogin: true,
        }),
      )
      .expect(201);
    const guest = await t.http().get('/v1/content').expect(200);
    const item = guest.body.items.find(
      (i: { id: string }) => i.id === made.body.id,
    );
    expect(item.text.en.summary).toBe(
      'Nobody needs your PIN to send you money.',
    );
    expect(item.text.en.sections).toEqual([]);
  });
});

describe('analytics and users', () => {
  it('counts events and lets a super admin suspend a user', async () => {
    const boss = await staffSignIn('super');
    const before = await t
      .http()
      .get('/v1/admin/analytics?days=7')
      .set(bearer(boss.token))
      .expect(200);

    const device = await t
      .http()
      .post('/v1/devices')
      .send({ platform: 'android' })
      .expect(200);
    const user = await signIn(t);
    await t
      .http()
      .post('/v1/events')
      .set(bearer(user.accessToken))
      .send({
        deviceId: device.body.deviceId,
        events: [
          { name: 'app_open' },
          { name: 'content_view', itemId: 'a_kyc' },
          {
            name: 'search',
            props: { query: 'call from 9876543210', results: 0 },
          },
          { name: 'helpline_tap', props: { helpline: '1930' } },
        ],
      })
      .expect(202);
    const bad = await t
      .http()
      .post('/v1/events')
      .send({ events: [{ name: 'not_an_event' }] })
      .expect(400);
    expect(bad.body.error.code).toBe('VALIDATION');

    const now = await t
      .http()
      .get('/v1/admin/analytics?days=7')
      .set(bearer(boss.token))
      .expect(200);
    expect(now.body.daily).toHaveLength(7);
    expect(now.body.totals.contentViews).toBe(
      before.body.totals.contentViews + 1,
    );
    expect(now.body.totals.searches).toBe(before.body.totals.searches + 1);
    expect(now.body.totals.users).toBe(before.body.totals.users + 1);
    expect(now.body.totals.activeToday).toBeGreaterThanOrEqual(1);
    // The phone number typed into search is never stored.
    expect(JSON.stringify(now.body.topSearches)).not.toContain('9876543210');
    expect(now.body.topSearches).toContainEqual({
      query: 'call from #',
      count: expect.any(Number),
      noResults: expect.any(Number),
    });

    // Users list: masked numbers, searchable by full number.
    const list = await t
      .http()
      .get('/v1/admin/users')
      .query({ q: user.phone })
      .set(bearer(boss.token))
      .expect(200);
    expect(list.body.total).toBe(1);
    expect(list.body.items[0].phoneMasked).toContain('•');
    expect(JSON.stringify(list.body)).not.toContain(user.phone);

    const id = list.body.items[0].id as string;
    await t
      .http()
      .post(`/v1/admin/users/${id}/suspend`)
      .set(bearer(boss.token))
      .expect(204);
    await t.http().get('/v1/me').set(bearer(user.accessToken)).expect(401);
    const req = await t
      .http()
      .post('/v1/auth/otp/request')
      .send({ phone: user.phone })
      .expect(200);
    const blocked = await t
      .http()
      .post('/v1/auth/otp/verify')
      .send({ phone: user.phone, code: req.body.devCode, name: 'Priya Sharma' })
      .expect(403);
    expect(blocked.body.error.code).toBe('ACCOUNT_SUSPENDED');

    await t
      .http()
      .delete(`/v1/admin/users/${id}`)
      .set(bearer(boss.token))
      .expect(204);
    const gone = await t
      .http()
      .get('/v1/admin/users')
      .query({ q: user.phone })
      .set(bearer(boss.token))
      .expect(200);
    expect(gone.body.total).toBe(0);
  });
});

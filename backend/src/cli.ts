/**
 * Command-line jobs that need the database but not the API:
 *
 *   npm run admin:create -- --email priya@cyberpotter.in --name "Priya" --role super
 *   npm run db:seed        (loads the launch content if the content table is empty)
 *   npm run admin:password -- --email admin@cyberpotter.local --password admin123
 *   node dist/cli bootstrap (development: seed content + a first super admin)
 *
 * In production run them as one-off tasks: node dist/cli <command> ...
 */
import { PrismaClient, type Prisma } from '@prisma/client';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { ADMIN_ROLES } from './modules/admin/admin.guard';
import { hashPassword, temporaryPassword } from './common/password';

function arg(name: string): string | undefined {
  const i = process.argv.indexOf(`--${name}`);
  return i > 0 ? process.argv[i + 1] : undefined;
}

function box(lines: string[]) {
  const w = Math.max(...lines.map((l) => l.length));
  console.log(`\n┌${'─'.repeat(w + 2)}┐`);
  for (const l of lines) console.log(`│ ${l.padEnd(w)} │`);
  console.log(`└${'─'.repeat(w + 2)}┘\n`);
}

async function createAdmin(
  prisma: PrismaClient,
  email: string,
  name: string,
  role: string,
  chosenPassword?: string,
) {
  const clean = email.trim().toLowerCase();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(clean))
    throw new Error('Give a valid --email.');
  if (!(ADMIN_ROLES as readonly string[]).includes(role))
    throw new Error(`--role must be one of: ${ADMIN_ROLES.join(', ')}`);
  if (await prisma.admin.findUnique({ where: { email: clean } }))
    throw new Error(`A staff account for ${clean} already exists.`);
  const password = chosenPassword ?? temporaryPassword();
  await prisma.admin.create({
    data: {
      email: clean,
      name: name.trim() || clean,
      role,
      passwordHash: await hashPassword(password),
      mustChangePassword: !chosenPassword,
    },
  });
  await prisma.auditLog.create({
    data: {
      adminEmail: 'command line',
      action: 'admin.create',
      targetType: 'admin',
      after: { email: clean, role },
    },
  });
  return { email: clean, password };
}

interface SeedItem {
  id: string;
  type: string;
  categoryId: string;
  severity: string;
  audience: { all: boolean; userTypes: string[]; ageBands: string[] };
  keywords: string[];
  requiresLogin: boolean;
  status: string;
  publishAt: string | null;
  readMinutes: number;
  relatedId: string | null;
  updatedAt: string;
  text: Prisma.InputJsonValue;
}

/** Loads prisma/seed/content.json (exported from the app's launch content). */
async function seedContent(prisma: PrismaClient): Promise<number> {
  if ((await prisma.content.count()) > 0) return 0;
  const file = join(__dirname, '..', 'prisma', 'seed', 'content.json');
  if (!existsSync(file)) return 0;
  const items = JSON.parse(readFileSync(file, 'utf8')) as SeedItem[];
  await prisma.content.createMany({
    data: items.map((c) => ({
      id: c.id,
      type: c.type,
      categoryId: c.categoryId,
      severity: c.severity,
      audienceAll: c.audience.all,
      userTypes: c.audience.userTypes,
      ageBands: c.audience.ageBands,
      keywords: c.keywords,
      requiresLogin: c.requiresLogin,
      status: c.status,
      publishAt: c.publishAt ? new Date(c.publishAt) : null,
      readMinutes: c.readMinutes,
      relatedId: c.relatedId,
      text: c.text,
      createdAt: new Date(c.updatedAt),
      updatedAt: new Date(c.updatedAt),
    })),
  });
  return items.length;
}

async function main() {
  try {
    process.loadEnvFile();
  } catch {
    // Deployed: real environment variables.
  }
  const command = process.argv[2];
  const prisma = new PrismaClient();
  try {
    await prisma.$connect();
  } catch {
    console.error(
      "Can't reach the database. For local development, start `npm run dev` first, then run this in a second window.",
    );
    process.exit(1);
  }
  try {
    if (command === 'create-admin') {
      const email = arg('email');
      const role = arg('role') ?? 'content';
      if (!email) throw new Error('Give --email (and --name, --role).');
      const made = await createAdmin(prisma, email, arg('name') ?? '', role);
      box([
        `Staff account created: ${made.email} (${role})`,
        `Temporary password:   ${made.password}`,
        'They choose a new password and set up an authenticator',
        'app the first time they sign in.',
      ]);
    } else if (command === 'set-password') {
      // Sets a staff password directly (e.g. an easy one for local testing).
      const email = arg('email')?.trim().toLowerCase();
      const password = arg('password');
      if (!email || !password || password.length < 4)
        throw new Error('Give --email and --password (4 or more characters).');
      const admin = await prisma.admin.findUnique({ where: { email } });
      if (!admin) throw new Error(`No staff account for ${email}.`);
      await prisma.$transaction([
        prisma.admin.update({
          where: { id: admin.id },
          data: {
            passwordHash: await hashPassword(password),
            mustChangePassword: false,
            status: 'active',
          },
        }),
        prisma.adminSession.updateMany({
          where: { adminId: admin.id, revokedAt: null },
          data: { revokedAt: new Date() },
        }),
        prisma.auditLog.create({
          data: {
            adminEmail: 'command line',
            action: 'admin.reset_password',
            targetType: 'admin',
            targetId: admin.id,
          },
        }),
      ]);
      console.log(`Password set for ${email}.`);
    } else if (command === 'seed') {
      const n = await seedContent(prisma);
      console.log(
        n
          ? `Loaded ${n} launch content items.`
          : 'Content already loaded; nothing to do.',
      );
    } else if (command === 'bootstrap') {
      // Development only: called by `npm run dev`.
      const n = await seedContent(prisma);
      if (n) console.log(`Loaded ${n} launch content items.`);
      const easy = process.env.ADMIN_EASY_LOGIN === 'true';
      if ((await prisma.admin.count()) === 0) {
        const made = await createAdmin(
          prisma,
          'admin@cyberpotter.local',
          'First admin',
          'super',
          easy ? 'admin123' : undefined,
        );
        if (easy)
          box([
            'First staff account (development only, easy sign-in)',
            `Email:    ${made.email}`,
            `Password: ${made.password}`,
            'Sign in at http://localhost:3000/admin/ (after building the',
            'panel) or http://localhost:5173/admin/ (npm run dev in admin/).',
          ]);
        else
          box([
            'First staff account (development only)',
            `Email:              ${made.email}`,
            `Temporary password: ${made.password}`,
            'Sign in at http://localhost:3000/admin/ (after building the',
            'panel) or http://localhost:5173/admin/ (npm run dev in admin/).',
            "You'll choose a new password and set up an authenticator app.",
          ]);
      }
    } else {
      console.log(
        'Commands: create-admin --email <e> --name <n> --role <super|content|expert|analytics>, set-password --email <e> --password <p>, seed, bootstrap',
      );
      process.exitCode = 1;
    }
  } catch (e) {
    console.error((e as Error).message);
    process.exitCode = 1;
  } finally {
    await prisma.$disconnect();
  }
}

void main();

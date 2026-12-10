import { HttpStatus, Injectable } from '@nestjs/common';
import type {
  GuardianConsent,
  Prisma,
  User,
  UserInstitute,
} from '@prisma/client';
import { Clock } from '../../common/clock';
import { CryptoService } from '../../common/crypto.service';
import { MINOR_AGE_BANDS } from '../../common/enums';
import { ApiError } from '../../common/errors';
import { cleanName, maskPhone, nameError } from '../../common/phone';
import { PrismaService } from '../../common/prisma.service';
import { InstitutesService } from '../institutes/institutes.service';
import type {
  ProfileDto,
  SetInstituteDto,
  UpdateProfileDto,
} from './users.dto';

type FullUser = User & {
  institute: UserInstitute | null;
  consents: GuardianConsent[];
};

const withRelations = {
  institute: true,
  consents: { orderBy: { createdAt: 'desc' }, take: 1 },
} satisfies Prisma.UserInclude;

const notFound = () =>
  new ApiError(
    HttpStatus.UNAUTHORIZED,
    'UNAUTHORIZED',
    'Please sign in again.',
  );

@Injectable()
export class UsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly institutes: InstitutesService,
    private readonly clock: Clock,
  ) {}

  async load(userId: string): Promise<FullUser> {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      include: withRelations,
    });
    if (!user || user.status !== 'active') throw notFound();
    return user;
  }

  toProfile(user: FullUser): ProfileDto {
    const phone = user.phoneEnc ? this.crypto.decrypt(user.phoneEnc) : null;
    const consent = user.consents[0];
    const minor =
      user.ageBand != null && MINOR_AGE_BANDS.includes(user.ageBand);
    return {
      id: user.id,
      name: user.name ?? '',
      phoneMasked: phone ? maskPhone(phone) : '',
      userType: user.userType,
      ageBand: user.ageBand,
      language: user.language,
      notifFrequency: user.notifFrequency,
      seniorMode: user.seniorMode,
      textScale: user.textScale,
      avatar: user.avatar,
      avatarColor: user.avatarColor,
      institute: user.institute
        ? {
            category: user.institute.category,
            name: user.institute.name,
            city: user.institute.city,
            placeId: user.institute.googlePlaceId,
            custom: user.institute.custom,
          }
        : null,
      guardianConsent: {
        required: minor,
        status: consent?.status ?? 'none',
        guardianPhone:
          consent?.guardianPhoneEnc && consent.status !== 'withdrawn'
            ? maskPhone(this.crypto.decrypt(consent.guardianPhoneEnc))
            : null,
        confirmedAt: consent?.confirmedAt?.toISOString() ?? null,
      },
      setupComplete: Boolean(
        user.name && user.institute && user.userType && user.ageBand,
      ),
      createdAt: user.createdAt.toISOString(),
    };
  }

  async profile(userId: string): Promise<ProfileDto> {
    return this.toProfile(await this.load(userId));
  }

  async update(userId: string, dto: UpdateProfileDto): Promise<ProfileDto> {
    const data: Prisma.UserUpdateInput = { ...dto };
    if (dto.name !== undefined) {
      const err = nameError(dto.name);
      if (err)
        throw new ApiError(HttpStatus.BAD_REQUEST, 'VALIDATION', err, {
          fields: { name: err },
        });
      data.name = cleanName(dto.name);
    }
    await this.load(userId);
    const user = await this.prisma.user.update({
      where: { id: userId },
      data,
      include: withRelations,
    });
    return this.toProfile(user);
  }

  async setInstitute(
    userId: string,
    dto: SetInstituteDto,
  ): Promise<ProfileDto> {
    await this.load(userId);
    const resolved = await this.institutes.resolve(dto);
    const row = {
      category: dto.category,
      name: resolved.name,
      city: resolved.city,
      googlePlaceId: resolved.placeId,
      custom: resolved.custom,
    };
    await this.prisma.userInstitute.upsert({
      where: { userId },
      create: { userId, ...row },
      update: row,
    });
    return this.profile(userId);
  }

  /** Everything we hold about the user, for the "Download my data" right. */
  async export(userId: string) {
    const user = await this.load(userId);
    const [sessions, devices, consents] = await Promise.all([
      this.prisma.session.findMany({
        where: { userId },
        select: {
          createdAt: true,
          lastUsedAt: true,
          revokedAt: true,
          device: { select: { platform: true } },
        },
        orderBy: { createdAt: 'desc' },
      }),
      this.prisma.device.findMany({
        where: { userId },
        select: {
          platform: true,
          appVersion: true,
          createdAt: true,
          lastSeen: true,
          fcmToken: true,
        },
      }),
      this.prisma.guardianConsent.findMany({
        where: { userId },
        orderBy: { createdAt: 'asc' },
      }),
    ]);
    const profile = this.toProfile(user);
    return {
      exportedAt: this.clock.now().toISOString(),
      profile: {
        ...profile,
        phone: user.phoneEnc
          ? `+91 ${this.crypto.decrypt(user.phoneEnc)}`
          : null,
      },
      privacyNoticeVersion: user.privacyNoticeVersion,
      guardianConsents: consents.map((c) => ({
        status: c.status,
        method: c.method,
        guardianPhone: c.guardianPhoneEnc
          ? maskPhone(this.crypto.decrypt(c.guardianPhoneEnc))
          : null,
        createdAt: c.createdAt,
        confirmedAt: c.confirmedAt,
        withdrawnAt: c.withdrawnAt,
      })),
      signIns: sessions.map((s) => ({
        platform: s.device?.platform ?? null,
        startedAt: s.createdAt,
        lastUsedAt: s.lastUsedAt,
        endedAt: s.revokedAt,
      })),
      devices: devices.map((d) => ({
        ...d,
        pushEnabled: d.fcmToken != null,
        fcmToken: undefined,
      })),
    };
  }

  /**
   * Signs out every device at once and erases personal data straight away.
   * The row stays as an empty tombstone so foreign keys from later features
   * (expert requests) can be anonymised rather than broken.
   */
  async delete(userId: string): Promise<void> {
    await this.load(userId);
    await this.erase(userId, 'account_deleted');
  }

  /** The erase itself, also used when staff delete an account (suspended ones too). */
  async erase(userId: string, reason: string): Promise<void> {
    const now = this.clock.now();
    await this.prisma.$transaction([
      this.prisma.session.updateMany({
        where: { userId, revokedAt: null },
        data: { revokedAt: now, revokeReason: reason },
      }),
      // Usage events stay for the totals, but no longer point at the person.
      this.prisma.event.updateMany({
        where: { userId },
        data: { userId: null },
      }),
      this.prisma.device.updateMany({
        where: { userId },
        data: { userId: null, fcmToken: null },
      }),
      this.prisma.userInstitute.deleteMany({ where: { userId } }),
      this.prisma.guardianConsent.updateMany({
        where: { userId },
        data: { guardianPhoneEnc: null, guardianPhoneHash: null },
      }),
      this.prisma.user.update({
        where: { id: userId },
        data: {
          status: 'deleted',
          deletedAt: now,
          name: null,
          phoneEnc: null,
          phoneHash: null,
          userType: null,
          ageBand: null,
          avatar: null,
          notifFrequency: null,
        },
      }),
    ]);
  }
}

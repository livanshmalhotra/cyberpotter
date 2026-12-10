import { HttpStatus, Inject, Injectable, Logger } from '@nestjs/common';
import { CryptoService } from '../../common/crypto.service';
import { ApiError } from '../../common/errors';
import {
  cleanName,
  maskPhone,
  nameError,
  normalizeIndianMobile,
  phoneError,
} from '../../common/phone';
import { PrismaService } from '../../common/prisma.service';
import { ENV, type Env } from '../../config/env';
import { SmsSender } from '../sms/sms.service';
import { UsersService } from '../users/users.service';
import type {
  OtpRequestResponseDto,
  OtpVerifyDto,
  SignInResponseDto,
} from './auth.dto';
import { OTP_RULES, OtpService } from './otp.service';
import { SessionsService } from './sessions.service';

const invalid = (field: string, message: string) =>
  new ApiError(HttpStatus.BAD_REQUEST, 'VALIDATION', message, {
    fields: { [field]: message },
  });

@Injectable()
export class AuthService {
  private readonly log = new Logger('Auth');

  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly otp: OtpService,
    private readonly sms: SmsSender,
    private readonly sessions: SessionsService,
    private readonly users: UsersService,
    @Inject(ENV) private readonly env: Env,
  ) {}

  private phone(input: string): string {
    const phone = normalizeIndianMobile(input);
    if (!phone) throw invalid('phone', phoneError(input));
    return phone;
  }

  async requestOtp(input: string, ip: string): Promise<OtpRequestResponseDto> {
    const phone = this.phone(input);
    const subject = this.crypto.phoneHash(phone);
    const { code, expiresInSec } = await this.otp.issue('login', subject, ip);
    try {
      await this.sms.send({ to: phone, template: 'otp', vars: { otp: code } });
    } catch {
      await this.otp.cancel('login', subject);
      throw new ApiError(
        HttpStatus.SERVICE_UNAVAILABLE,
        'SMS_FAILED',
        "We couldn't send the code. Please try again in a minute.",
      );
    }
    return {
      phoneMasked: maskPhone(phone),
      expiresInSec,
      resendInSec: OTP_RULES.resendCooldownSec,
      codeLength: OTP_RULES.codeLength,
      ...(this.env.otpDevEcho ? { devCode: code } : {}),
    };
  }

  /**
   * Checks the code, then signs in, creating the account on first sign-in.
   * The name is checked before the code, so a typo in the name doesn't use
   * up one of the 5 tries.
   */
  async verifyOtp(dto: OtpVerifyDto, ip: string): Promise<SignInResponseDto> {
    const phone = this.phone(dto.phone);
    const err = nameError(dto.name);
    if (err) throw invalid('name', err);

    const phoneHash = this.crypto.phoneHash(phone);
    await this.otp.verify('login', phoneHash, dto.code, ip);

    const existing = await this.prisma.user.findUnique({
      where: { phoneHash },
    });
    if (existing?.status === 'suspended')
      throw new ApiError(
        HttpStatus.FORBIDDEN,
        'ACCOUNT_SUSPENDED',
        'This account has been paused by Cyber Potter. You can still use the app as a guest.',
      );
    const isNewUser = !existing;
    const user = await this.prisma.user.upsert({
      where: { phoneHash },
      update: {},
      create: {
        name: cleanName(dto.name),
        phoneHash,
        phoneEnc: this.crypto.encrypt(phone),
        privacyNoticeVersion: this.env.privacyNoticeVersion,
      },
    });

    let deviceId: string | null = null;
    if (dto.deviceId) {
      const device = await this.prisma.device.updateMany({
        where: { id: dto.deviceId },
        data: { userId: user.id, lastSeen: new Date() },
      });
      deviceId = device.count ? dto.deviceId : null;
    }

    const tokens = await this.sessions.start(user.id, deviceId);
    this.log.log(
      `Signed in ${isNewUser ? 'new' : 'returning'} user ${user.id}`,
    );
    return { ...tokens, isNewUser, user: await this.users.profile(user.id) };
  }
}

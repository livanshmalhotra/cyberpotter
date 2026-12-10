import {
  Body,
  Controller,
  Delete,
  HttpCode,
  HttpStatus,
  Inject,
  Injectable,
  Ip,
  Post,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { IsString, MaxLength } from 'class-validator';
import { AuthGuard, CurrentUser, type AuthUser } from '../../common/auth.guard';
import { Clock } from '../../common/clock';
import { CryptoService } from '../../common/crypto.service';
import { ApiError } from '../../common/errors';
import {
  maskPhone,
  normalizeIndianMobile,
  phoneError,
} from '../../common/phone';
import { PrismaService } from '../../common/prisma.service';
import { ENV, type Env } from '../../config/env';
import { OTP_RULES, OtpService } from '../auth/otp.service';
import { SmsSender } from '../sms/sms.service';
import { ProfileDto } from './users.dto';
import { UsersService } from './users.service';

export class StartConsentDto {
  @ApiProperty({
    example: '9123456780',
    description: "Parent or guardian's 10-digit mobile",
  })
  @IsString()
  @MaxLength(20)
  guardianPhone!: string;
}

export class ConfirmConsentDto {
  @ApiProperty({
    example: '123456',
    description: 'The code sent to the guardian',
  })
  @IsString()
  @MaxLength(10)
  code!: string;
}

class StartConsentResponseDto {
  @ApiProperty({ example: '+91 91••• ••780' }) guardianPhoneMasked!: string;
  @ApiProperty() expiresInSec!: number;
  @ApiProperty() resendInSec!: number;
  @ApiPropertyOptional({ description: 'Development only' }) devCode?: string;
}

const bad = (code: string, message: string) =>
  new ApiError(HttpStatus.BAD_REQUEST, code, message);

/**
 * Verifiable guardian consent for under-18s (DPDP Act). The guardian gets a
 * code on their own phone and the child enters it, which shows the guardian
 * agreed. The method still needs sign-off from legal counsel.
 */
@Injectable()
export class GuardianConsentService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly crypto: CryptoService,
    private readonly otp: OtpService,
    private readonly sms: SmsSender,
    private readonly users: UsersService,
    private readonly clock: Clock,
    @Inject(ENV) private readonly env: Env,
  ) {}

  async start(
    userId: string,
    input: string,
    ip: string,
  ): Promise<StartConsentResponseDto> {
    const user = await this.users.load(userId);
    const phone = normalizeIndianMobile(input);
    if (!phone)
      throw new ApiError(
        HttpStatus.BAD_REQUEST,
        'VALIDATION',
        phoneError(input),
      );
    const hash = this.crypto.phoneHash(phone);
    if (hash === user.phoneHash) {
      throw bad(
        'GUARDIAN_SAME_PHONE',
        "Use your parent or guardian's number, not your own.",
      );
    }

    const { code, expiresInSec } = await this.otp.issue('guardian', userId, ip);
    try {
      await this.sms.send({
        to: phone,
        template: 'guardian_consent',
        vars: { name: user.name ?? 'Your child', otp: code },
      });
    } catch {
      await this.otp.cancel('guardian', userId);
      throw new ApiError(
        HttpStatus.SERVICE_UNAVAILABLE,
        'SMS_FAILED',
        "We couldn't send the code. Please try again.",
      );
    }

    // Keep one pending request; a new number replaces the last pending one.
    await this.prisma.guardianConsent.deleteMany({
      where: { userId, status: 'pending' },
    });
    await this.prisma.guardianConsent.create({
      data: {
        userId,
        guardianPhoneHash: hash,
        guardianPhoneEnc: this.crypto.encrypt(phone),
        noticeVersion: this.env.privacyNoticeVersion,
      },
    });
    return {
      guardianPhoneMasked: maskPhone(phone),
      expiresInSec,
      resendInSec: OTP_RULES.resendCooldownSec,
      ...(this.env.otpDevEcho ? { devCode: code } : {}),
    };
  }

  async confirm(userId: string, code: string, ip: string): Promise<ProfileDto> {
    const pending = await this.prisma.guardianConsent.findFirst({
      where: { userId, status: 'pending' },
      orderBy: { createdAt: 'desc' },
    });
    if (!pending)
      throw bad(
        'OTP_NOT_REQUESTED',
        "Enter your parent or guardian's number first.",
      );
    await this.otp.verify('guardian', userId, code, ip);
    const now = this.clock.now();
    await this.prisma.$transaction([
      this.prisma.guardianConsent.updateMany({
        where: { userId, status: 'confirmed' },
        data: { status: 'withdrawn', withdrawnAt: now },
      }),
      this.prisma.guardianConsent.update({
        where: { id: pending.id },
        data: { status: 'confirmed', confirmedAt: now },
      }),
    ]);
    return this.users.profile(userId);
  }

  async withdraw(userId: string): Promise<ProfileDto> {
    await this.prisma.guardianConsent.updateMany({
      where: { userId, status: { in: ['pending', 'confirmed'] } },
      data: { status: 'withdrawn', withdrawnAt: this.clock.now() },
    });
    return this.users.profile(userId);
  }
}

@ApiTags('me')
@ApiBearerAuth()
@Controller('v1/me/guardian-consent')
@UseGuards(AuthGuard)
export class GuardianConsentController {
  constructor(private readonly consent: GuardianConsentService) {}

  @Post()
  @HttpCode(200)
  @ApiOperation({
    summary: "Send a confirmation code to the parent or guardian's phone",
  })
  @ApiOkResponse({ type: StartConsentResponseDto })
  start(
    @CurrentUser() auth: AuthUser,
    @Body() dto: StartConsentDto,
    @Ip() ip: string,
  ) {
    return this.consent.start(auth.userId, dto.guardianPhone, ip);
  }

  @Post('confirm')
  @HttpCode(200)
  @ApiOperation({ summary: "Enter the guardian's code to record consent" })
  @ApiOkResponse({ type: ProfileDto })
  confirm(
    @CurrentUser() auth: AuthUser,
    @Body() dto: ConfirmConsentDto,
    @Ip() ip: string,
  ) {
    return this.consent.confirm(auth.userId, dto.code, ip);
  }

  @Delete()
  @ApiOperation({ summary: 'Withdraw guardian consent' })
  @ApiOkResponse({ type: ProfileDto })
  withdraw(@CurrentUser() auth: AuthUser) {
    return this.consent.withdraw(auth.userId);
  }
}

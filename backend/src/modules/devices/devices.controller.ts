import {
  Body,
  Controller,
  HttpCode,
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
import { IsIn, IsOptional, IsString, IsUUID, MaxLength } from 'class-validator';
import {
  AuthGuard,
  CurrentUser,
  OptionalAuth,
  type AuthUser,
} from '../../common/auth.guard';
import { Clock } from '../../common/clock';
import { PLATFORMS } from '../../common/enums';
import { PrismaService } from '../../common/prisma.service';
import { RateLimiter } from '../../common/rate-limiter';

export class RegisterDeviceDto {
  @ApiPropertyOptional({
    description:
      'Send the ID you got last time to update it instead of making a new one',
  })
  @IsOptional()
  @IsUUID()
  deviceId?: string;

  @ApiProperty({ enum: PLATFORMS }) @IsIn(PLATFORMS) platform!: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(40)
  appVersion?: string;
  @ApiPropertyOptional({
    description: 'Firebase Cloud Messaging token, once push is allowed',
  })
  @IsOptional()
  @IsString()
  @MaxLength(4096)
  fcmToken?: string;
}

class DeviceResponseDto {
  @ApiProperty() deviceId!: string;
}

/** Guests and signed-in users both register their phone, so urgent alerts can reach everyone. */
@ApiTags('devices')
@ApiBearerAuth()
@Controller('v1/devices')
@UseGuards(AuthGuard)
export class DevicesController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly limiter: RateLimiter,
    private readonly clock: Clock,
  ) {}

  @Post()
  @HttpCode(200)
  @OptionalAuth()
  @ApiOperation({
    summary: 'Register or update this phone. Works without signing in.',
  })
  @ApiOkResponse({ type: DeviceResponseDto })
  async register(
    @Body() dto: RegisterDeviceDto,
    @Ip() ip: string,
    @CurrentUser() auth?: AuthUser,
  ): Promise<DeviceResponseDto> {
    await this.limiter.hit({
      key: `dev:ip:${ip}`,
      max: 30,
      windowSec: 3600,
      message: 'Too many requests. Please try later.',
    });
    const data = {
      platform: dto.platform,
      appVersion: dto.appVersion ?? null,
      ...(dto.fcmToken !== undefined ? { fcmToken: dto.fcmToken } : {}),
      lastSeen: this.clock.now(),
      ...(auth ? { userId: auth.userId } : {}),
    };
    if (dto.deviceId) {
      // A guest can't claim a signed-in user's device, and a user can't take another user's.
      const { count } = await this.prisma.device.updateMany({
        where: {
          id: dto.deviceId,
          OR: [{ userId: null }, ...(auth ? [{ userId: auth.userId }] : [])],
        },
        data,
      });
      if (count) return { deviceId: dto.deviceId };
    }
    const device = await this.prisma.device.create({ data });
    return { deviceId: device.id };
  }
}

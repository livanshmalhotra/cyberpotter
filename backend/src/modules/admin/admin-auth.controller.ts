import {
  Body,
  Controller,
  Get,
  HttpCode,
  Ip,
  Post,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import {
  IsEmail,
  IsIn,
  IsOptional,
  IsString,
  Length,
  MaxLength,
} from 'class-validator';
import { AdminGuard, CurrentAdmin, type AuthAdmin } from './admin.guard';
import { AdminAuthService } from './admin-auth.service';

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

export class AdminLoginDto {
  @ApiProperty({ example: 'priya@cyberpotter.in' })
  @Transform(trim)
  @IsEmail({}, { message: 'Enter a valid email address.' })
  @MaxLength(200)
  email!: string;

  @ApiProperty() @IsString() @Length(1, 200) password!: string;

  @ApiPropertyOptional({ enum: ['web', 'app'], default: 'web' })
  @IsOptional()
  @IsIn(['web', 'app'])
  client?: 'web' | 'app';
}

export class AdminTicketPasswordDto {
  @ApiProperty() @IsString() @Length(10, 100) ticket!: string;
  @ApiProperty({ description: 'At least 12 characters' })
  @IsString()
  @Length(1, 200)
  newPassword!: string;
}

export class AdminTicketCodeDto {
  @ApiProperty() @IsString() @Length(10, 100) ticket!: string;
  @ApiProperty({ description: '6-digit code from the authenticator app' })
  @Transform(trim)
  @IsString()
  @Length(6, 7)
  code!: string;
}

export class AdminChangePasswordDto {
  @ApiProperty() @IsString() @Length(1, 200) currentPassword!: string;
  @ApiProperty() @IsString() @Length(1, 200) newPassword!: string;
}

/**
 * Staff sign-in, in up to three steps: password, then (first time) a new
 * password, then a code from an authenticator app. Each step returns a short
 * ticket for the next; only the last returns a session token.
 */
@ApiTags('admin: sign-in')
@Controller('v1/admin')
export class AdminAuthController {
  constructor(private readonly auth: AdminAuthService) {}

  @Post('auth/login')
  @HttpCode(200)
  @ApiOperation({
    summary:
      'Step 1: email and password. Returns a ticket and the next step: change_password, setup_2fa or verify_2fa.',
  })
  login(@Body() dto: AdminLoginDto, @Ip() ip: string) {
    return this.auth.login(dto.email, dto.password, dto.client ?? 'web', ip);
  }

  @Post('auth/password')
  @HttpCode(200)
  @ApiOperation({
    summary: 'Step 2 (first sign-in or after a reset): choose a new password.',
  })
  password(@Body() dto: AdminTicketPasswordDto) {
    return this.auth.changePasswordWithTicket(dto.ticket, dto.newPassword);
  }

  @Post('auth/2fa')
  @HttpCode(200)
  @ApiOperation({
    summary:
      'Last step: the 6-digit authenticator code. Returns the staff session token (12 hours).',
  })
  code(@Body() dto: AdminTicketCodeDto) {
    return this.auth.verifyCode(dto.ticket, dto.code);
  }

  @Post('auth/logout')
  @HttpCode(204)
  @UseGuards(AdminGuard)
  @ApiBearerAuth()
  async logout(@CurrentAdmin() who: AuthAdmin) {
    await this.auth.logout(who);
  }

  @Get('me')
  @UseGuards(AdminGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'The signed-in staff member and what they may do' })
  me(@CurrentAdmin() who: AuthAdmin) {
    return this.auth.me(who);
  }

  @Post('me/password')
  @HttpCode(204)
  @UseGuards(AdminGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Change own password; other sessions sign out' })
  async changePassword(
    @CurrentAdmin() who: AuthAdmin,
    @Body() dto: AdminChangePasswordDto,
  ) {
    await this.auth.changeOwnPassword(
      who,
      dto.currentPassword,
      dto.newPassword,
    );
  }
}

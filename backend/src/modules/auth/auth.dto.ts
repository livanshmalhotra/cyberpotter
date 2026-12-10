import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsString, IsUUID, MaxLength } from 'class-validator';
import { ProfileDto } from '../users/users.dto';

export class OtpRequestDto {
  @ApiProperty({
    example: '9876543210',
    description: '10-digit Indian mobile; +91, 91 or 0 prefixes are accepted',
  })
  @IsString()
  @MaxLength(20)
  phone!: string;
}

export class OtpRequestResponseDto {
  @ApiProperty({ example: '+91 98••• ••210' }) phoneMasked!: string;
  @ApiProperty({ example: 300 }) expiresInSec!: number;
  @ApiProperty({ example: 30 }) resendInSec!: number;
  @ApiProperty({ example: 6 }) codeLength!: number;
  @ApiPropertyOptional({
    description:
      'Development only (OTP_DEV_ECHO). Never present in production.',
  })
  devCode?: string;
}

export class OtpVerifyDto {
  @ApiProperty({ example: '9876543210' })
  @IsString()
  @MaxLength(20)
  phone!: string;
  @ApiProperty({ example: '123456' }) @IsString() @MaxLength(10) code!: string;
  @ApiProperty({
    example: 'Priya Sharma',
    description:
      'Required. Saved for new users; existing users keep their name.',
  })
  @IsString()
  @MaxLength(80)
  name!: string;
  @ApiPropertyOptional({
    description: 'From POST /v1/devices, to tie the session to this phone',
  })
  @IsOptional()
  @IsUUID()
  deviceId?: string;
}

export class TokensDto {
  @ApiProperty() accessToken!: string;
  @ApiProperty({ example: 900 }) accessTokenExpiresInSec!: number;
  @ApiProperty({
    description: 'Rotates on every use. Keep it in secure storage.',
  })
  refreshToken!: string;
  @ApiProperty() refreshTokenExpiresAt!: string;
}

export class SignInResponseDto extends TokensDto {
  @ApiProperty() isNewUser!: boolean;
  @ApiProperty({ type: ProfileDto }) user!: ProfileDto;
}

export class RefreshDto {
  @ApiProperty() @IsString() @MaxLength(200) refreshToken!: string;
}

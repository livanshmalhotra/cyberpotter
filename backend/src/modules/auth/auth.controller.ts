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
  ApiNoContentResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';
import { AuthGuard, CurrentUser, type AuthUser } from '../../common/auth.guard';
import {
  OtpRequestDto,
  OtpRequestResponseDto,
  OtpVerifyDto,
  RefreshDto,
  SignInResponseDto,
  TokensDto,
} from './auth.dto';
import { AuthService } from './auth.service';
import { SessionsService } from './sessions.service';

@ApiTags('auth')
@Controller('v1/auth')
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly sessions: SessionsService,
  ) {}

  @Post('otp/request')
  @HttpCode(200)
  @ApiOperation({
    summary:
      'Send a 6-digit code by SMS. 30 s between sends, 4 per 15 minutes.',
  })
  @ApiOkResponse({ type: OtpRequestResponseDto })
  request(@Body() dto: OtpRequestDto, @Ip() ip: string) {
    return this.auth.requestOtp(dto.phone, ip);
  }

  @Post('otp/verify')
  @HttpCode(200)
  @ApiOperation({
    summary:
      'Check the code and sign in (creates the account on first sign-in). Name is required.',
  })
  @ApiOkResponse({ type: SignInResponseDto })
  verify(@Body() dto: OtpVerifyDto, @Ip() ip: string) {
    return this.auth.verifyOtp(dto, ip);
  }

  @Post('refresh')
  @HttpCode(200)
  @ApiOperation({
    summary:
      'Swap a refresh token for new tokens. The old refresh token stops working.',
  })
  @ApiOkResponse({ type: TokensDto })
  refresh(@Body() dto: RefreshDto) {
    return this.sessions.refresh(dto.refreshToken);
  }

  @Post('logout')
  @HttpCode(204)
  @UseGuards(AuthGuard)
  @ApiBearerAuth()
  @ApiNoContentResponse()
  async logout(@CurrentUser() auth: AuthUser) {
    await this.sessions.revoke(auth.sessionId, 'logout');
  }
}

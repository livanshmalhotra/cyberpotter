import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Patch,
  Put,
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
import { ProfileDto, SetInstituteDto, UpdateProfileDto } from './users.dto';
import { UsersService } from './users.service';

@ApiTags('me')
@ApiBearerAuth()
@Controller('v1/me')
@UseGuards(AuthGuard)
export class UsersController {
  constructor(private readonly users: UsersService) {}

  @Get()
  @ApiOkResponse({ type: ProfileDto })
  me(@CurrentUser() auth: AuthUser) {
    return this.users.profile(auth.userId);
  }

  @Patch()
  @ApiOperation({
    summary:
      'Update name, setup answers and preferences (Senior Safety Mode, text size)',
  })
  @ApiOkResponse({ type: ProfileDto })
  update(@CurrentUser() auth: AuthUser, @Body() dto: UpdateProfileDto) {
    return this.users.update(auth.userId, dto);
  }

  @Put('institute')
  @ApiOperation({
    summary:
      'Set the institute: a placeId from suggestions, or a typed name. It cannot be removed.',
  })
  @ApiOkResponse({ type: ProfileDto })
  setInstitute(@CurrentUser() auth: AuthUser, @Body() dto: SetInstituteDto) {
    return this.users.setInstitute(auth.userId, dto);
  }

  @Get('export')
  @ApiOperation({
    summary: 'Download all personal data we hold (DPDP right of access)',
  })
  export(@CurrentUser() auth: AuthUser) {
    return this.users.export(auth.userId);
  }

  @Delete()
  @HttpCode(204)
  @ApiOperation({
    summary:
      'Delete the account: signs out every device now and erases personal data',
  })
  @ApiNoContentResponse()
  async remove(@CurrentUser() auth: AuthUser) {
    await this.users.delete(auth.userId);
  }
}

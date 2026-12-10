import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Inject,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { Transform, Type } from 'class-transformer';
import {
  IsEmail,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Length,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import {
  AGE_BAND_LABELS,
  AGE_BANDS,
  CATEGORIES,
  CONTENT_TYPE_LABELS,
  LANGUAGES,
  USER_TYPE_LABELS,
  USER_TYPES,
} from '../../common/enums';
import {
  ADMIN_ROLES,
  AdminGuard,
  CurrentAdmin,
  Needs,
  ROLE_LABELS,
  type AuthAdmin,
} from './admin.guard';
import { AdminUsersService } from './admin-users.service';
import { AdminsService } from './admins.service';
import { AnalyticsService } from './analytics.service';
import { AuditService } from './audit.service';
import { EVENT_NAMES } from '../events/events.controller';
import { ENV, type Env } from '../../config/env';

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

class PageQuery {
  @ApiPropertyOptional({ default: 1 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(10_000)
  page?: number;
}

export class UserListQuery extends PageQuery {
  @ApiPropertyOptional({
    description: 'Name, institute, or a full 10-digit mobile number',
  })
  @IsOptional()
  @IsString()
  @MaxLength(100)
  q?: string;
  @ApiPropertyOptional({ enum: USER_TYPES })
  @IsOptional()
  @IsIn(USER_TYPES)
  userType?: string;
  @ApiPropertyOptional({ enum: AGE_BANDS })
  @IsOptional()
  @IsIn(AGE_BANDS)
  ageBand?: string;
  @ApiPropertyOptional({ enum: ['active', 'suspended', 'deleted'] })
  @IsOptional()
  @IsIn(['active', 'suspended', 'deleted'])
  status?: string;
}

export class AuditQuery extends PageQuery {
  @ApiPropertyOptional({ description: 'e.g. content, content.publish, user' })
  @IsOptional()
  @IsString()
  @MaxLength(60)
  action?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(20)
  targetType?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(64)
  targetId?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(200)
  adminEmail?: string;
}

export class AnalyticsQuery {
  @ApiPropertyOptional({ enum: [7, 30, 90], default: 30 })
  @IsOptional()
  @Type(() => Number)
  @IsIn([7, 30, 90])
  days?: number;
}

export class CreateAdminDto {
  @ApiProperty()
  @Transform(trim)
  @IsEmail({}, { message: 'Enter a valid email address.' })
  @MaxLength(200)
  email!: string;
  @ApiProperty() @Transform(trim) @IsString() @Length(2, 80) name!: string;
  @ApiProperty({ enum: ADMIN_ROLES }) @IsIn(ADMIN_ROLES) role!: string;
  @ApiPropertyOptional({
    description: 'Leave out for a random temporary password',
  })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  password?: string;
}

export class ResetPasswordDto {
  @ApiPropertyOptional({
    description: 'Leave out for a random temporary password',
  })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  password?: string;
}

export class UpdateAdminDto {
  @ApiPropertyOptional()
  @IsOptional()
  @Transform(trim)
  @IsString()
  @Length(2, 80)
  name?: string;
  @ApiPropertyOptional({ enum: ADMIN_ROLES })
  @IsOptional()
  @IsIn(ADMIN_ROLES)
  role?: string;
  @ApiPropertyOptional({ enum: ['active', 'disabled'] })
  @IsOptional()
  @IsIn(['active', 'disabled'])
  status?: string;
}

@ApiTags('admin')
@ApiBearerAuth()
@Controller('v1/admin')
@UseGuards(AdminGuard)
export class AdminController {
  constructor(
    private readonly analytics: AnalyticsService,
    private readonly audit: AuditService,
    @Inject(ENV) private readonly env: Env,
  ) {}

  @Get('meta')
  @ApiOperation({
    summary: 'Lists the panel needs: topics, user types, age groups, roles',
  })
  meta() {
    return {
      categories: CATEGORIES,
      contentTypes: Object.entries(CONTENT_TYPE_LABELS).map(([id, label]) => ({
        id,
        label,
      })),
      severities: [
        { id: 'info', label: 'Heads up' },
        { id: 'important', label: 'Important' },
        { id: 'urgent', label: 'Urgent' },
      ],
      userTypes: Object.entries(USER_TYPE_LABELS).map(([id, label]) => ({
        id,
        label,
      })),
      ageBands: Object.entries(AGE_BAND_LABELS).map(([id, label]) => ({
        id,
        label,
      })),
      languages: LANGUAGES,
      roles: Object.entries(ROLE_LABELS).map(([id, label]) => ({ id, label })),
      events: EVENT_NAMES,
      /** Development only: staff sign in without an authenticator code. */
      easyLogin: this.env.adminEasyLogin,
    };
  }

  @Get('analytics')
  @Needs('analytics.read')
  @ApiOperation({
    summary: 'Dashboard figures for the last 7, 30 or 90 days (India time)',
  })
  summary(@Query() q: AnalyticsQuery) {
    return this.analytics.summary(q.days ?? 30);
  }

  @Get('audit')
  @Needs('audit.read')
  @ApiOperation({ summary: 'Every staff change, newest first' })
  auditLog(@Query() q: AuditQuery) {
    return this.audit.list({ ...q, page: q.page ?? 1 });
  }
}

@ApiTags('admin: users')
@ApiBearerAuth()
@Controller('v1/admin/users')
@UseGuards(AdminGuard)
export class AdminUsersController {
  constructor(private readonly users: AdminUsersService) {}

  @Get()
  @Needs('users.read')
  @ApiOperation({
    summary: 'App users, newest first. Phone numbers are masked.',
  })
  list(@Query() q: UserListQuery) {
    return this.users.list({ ...q, page: q.page ?? 1 });
  }

  @Post(':id/suspend')
  @HttpCode(204)
  @Needs('users.manage')
  @ApiOperation({
    summary: 'Pause an account: signs out every device and blocks sign-in',
  })
  async suspend(
    @CurrentAdmin() who: AuthAdmin,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    await this.users.suspend(who, id);
  }

  @Post(':id/reactivate')
  @HttpCode(204)
  @Needs('users.manage')
  async reactivate(
    @CurrentAdmin() who: AuthAdmin,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    await this.users.reactivate(who, id);
  }

  @Delete(':id')
  @HttpCode(204)
  @Needs('users.manage')
  @ApiOperation({ summary: 'Erase the account and its personal data' })
  async remove(
    @CurrentAdmin() who: AuthAdmin,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    await this.users.remove(who, id);
  }
}

@ApiTags('admin: staff')
@ApiBearerAuth()
@Controller('v1/admin/admins')
@UseGuards(AdminGuard)
export class AdminsController {
  constructor(private readonly admins: AdminsService) {}

  @Get()
  @Needs('admins.manage')
  list() {
    return this.admins.list();
  }

  @Post()
  @Needs('admins.manage')
  @ApiOperation({
    summary: 'Add a staff member. Returns a temporary password, shown once.',
  })
  create(@CurrentAdmin() who: AuthAdmin, @Body() dto: CreateAdminDto) {
    return this.admins.create(who, dto);
  }

  @Patch(':id')
  @Needs('admins.manage')
  @ApiOperation({ summary: 'Change name, role, or turn the account on or off' })
  update(
    @CurrentAdmin() who: AuthAdmin,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateAdminDto,
  ) {
    return this.admins.update(who, id, dto);
  }

  @Post(':id/reset-password')
  @HttpCode(200)
  @Needs('admins.manage')
  resetPassword(
    @CurrentAdmin() who: AuthAdmin,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ResetPasswordDto,
  ) {
    return this.admins.resetPassword(who, id, dto.password);
  }

  @Post(':id/reset-2fa')
  @HttpCode(204)
  @Needs('admins.manage')
  @ApiOperation({
    summary: 'For a lost phone: they set up 2-step verification again',
  })
  async resetTwoStep(
    @CurrentAdmin() who: AuthAdmin,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    await this.admins.resetTwoStep(who, id);
  }
}

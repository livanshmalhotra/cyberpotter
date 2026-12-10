import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  HttpCode,
  Param,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOperation,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { Allow, IsIn, IsOptional, IsString, MaxLength } from 'class-validator';
import {
  AuthGuard,
  CurrentUser,
  OptionalAuth,
  type AuthUser,
} from '../../common/auth.guard';
import { CONTENT_TYPES } from '../../common/enums';
import {
  AdminGuard,
  CurrentAdmin,
  Needs,
  type AuthAdmin,
} from '../admin/admin.guard';
import { ContentService } from './content.service';

/** The app's content feed. */
@ApiTags('content')
@Controller('v1/content')
@UseGuards(AuthGuard)
export class ContentController {
  constructor(private readonly content: ContentService) {}

  @Get()
  @OptionalAuth()
  @ApiBearerAuth()
  @Header('Cache-Control', 'private, no-cache')
  @ApiOperation({
    summary:
      'Live content for this viewer (guests: "All users" items only). Send If-None-Match to get 304 when nothing changed.',
  })
  feed(@CurrentUser() auth?: AuthUser) {
    return this.content.feed(auth?.userId ?? null);
  }
}

export class ContentListQuery {
  @ApiPropertyOptional({ enum: CONTENT_TYPES })
  @IsOptional()
  @IsIn(CONTENT_TYPES)
  type?: string;

  @ApiPropertyOptional({
    enum: ['live', 'scheduled', 'draft', 'published', 'withdrawn'],
  })
  @IsOptional()
  @IsIn(['live', 'scheduled', 'draft', 'published', 'withdrawn'])
  status?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(40)
  categoryId?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(100) q?: string;
}

/** Checked in full by checkContent, which reports every problem by field. */
export class ContentBodyDto {
  @ApiPropertyOptional({ enum: CONTENT_TYPES }) @Allow() type?: unknown;
  @ApiPropertyOptional() @Allow() categoryId?: unknown;
  @ApiPropertyOptional({ enum: ['info', 'important', 'urgent'] })
  @Allow()
  severity?: unknown;
  @ApiPropertyOptional({
    example: { all: false, userTypes: ['student'], ageBands: ['a14to15'] },
  })
  @Allow()
  audience?: unknown;
  @ApiPropertyOptional({ type: [String] }) @Allow() keywords?: unknown;
  @ApiPropertyOptional() @Allow() requiresLogin?: unknown;
  @ApiPropertyOptional({ enum: ['draft', 'published', 'scheduled'] })
  @Allow()
  status?: unknown;
  @ApiPropertyOptional({ description: 'ISO time, for scheduled' })
  @Allow()
  publishAt?: unknown;
  @ApiPropertyOptional() @Allow() readMinutes?: unknown;
  @ApiPropertyOptional() @Allow() relatedId?: unknown;
  @ApiPropertyOptional({
    example: {
      en: {
        title: 'Fake electricity bill calls',
        summary: 'Callers say your power will be cut tonight.',
        sections: [
          {
            heading: "What's happening",
            body: '...',
            bullets: [],
            tone: 'normal',
          },
        ],
        frames: [],
      },
    },
  })
  @Allow()
  text?: unknown;
  /** Ignored: kept so the app can send an item back as it received it. */
  @Allow() id?: unknown;
  @Allow() updatedAt?: unknown;
  @Allow() live?: unknown;
}

export class PublishDto {
  @ApiPropertyOptional({
    description: 'ISO time in the future to schedule; leave out to publish now',
  })
  @IsOptional()
  @IsString()
  at?: string;
}

@ApiTags('admin: content')
@ApiBearerAuth()
@Controller('v1/admin/content')
@UseGuards(AdminGuard)
export class AdminContentController {
  constructor(private readonly content: ContentService) {}

  @Get()
  @Needs('content.read')
  @ApiOperation({ summary: 'All content, any status, newest change first' })
  list(@Query() q: ContentListQuery) {
    return this.content.list(q);
  }

  @Get(':id')
  @Needs('content.read')
  get(@Param('id') id: string) {
    return this.content.get(id);
  }

  @Post()
  @Needs('content.write')
  @ApiOperation({ summary: 'Create an item (draft, publish now or schedule)' })
  create(@CurrentAdmin() who: AuthAdmin, @Body() body: ContentBodyDto) {
    return this.content.create(who, body);
  }

  @Put(':id')
  @Needs('content.write')
  @ApiOperation({ summary: 'Replace an item' })
  update(
    @CurrentAdmin() who: AuthAdmin,
    @Param('id') id: string,
    @Body() body: ContentBodyDto,
  ) {
    return this.content.update(who, id, body);
  }

  @Post(':id/publish')
  @HttpCode(200)
  @Needs('content.write')
  @ApiOperation({ summary: 'Publish now, or schedule with "at"' })
  publish(
    @CurrentAdmin() who: AuthAdmin,
    @Param('id') id: string,
    @Body() dto: PublishDto,
  ) {
    return this.content.setStatus(who, id, 'publish', dto.at);
  }

  @Post(':id/withdraw')
  @HttpCode(200)
  @Needs('content.write')
  @ApiOperation({ summary: 'Take it out of the app for everyone' })
  withdraw(@CurrentAdmin() who: AuthAdmin, @Param('id') id: string) {
    return this.content.setStatus(who, id, 'withdraw');
  }

  @Post(':id/draft')
  @HttpCode(200)
  @Needs('content.write')
  draft(@CurrentAdmin() who: AuthAdmin, @Param('id') id: string) {
    return this.content.setStatus(who, id, 'draft');
  }

  @Delete(':id')
  @HttpCode(204)
  @Needs('content.write')
  @ApiOperation({ summary: 'Delete a draft or withdrawn item' })
  async remove(@CurrentAdmin() who: AuthAdmin, @Param('id') id: string) {
    await this.content.remove(who, id);
  }
}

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
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { Prisma } from '@prisma/client';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsIn,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  ValidateNested,
} from 'class-validator';
import {
  AuthGuard,
  CurrentUser,
  OptionalAuth,
  type AuthUser,
} from '../../common/auth.guard';
import { Clock } from '../../common/clock';
import { PrismaService } from '../../common/prisma.service';
import { RateLimiter } from '../../common/rate-limiter';

export const EVENT_NAMES = [
  'app_open',
  'content_view',
  'search',
  'chatbot_message',
  'short_view',
  'helpline_tap',
  'report_guide',
  'expert_request',
  'share',
] as const;

export class EventDto {
  @ApiProperty({ enum: EVENT_NAMES }) @IsIn(EVENT_NAMES) name!: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(64)
  itemId?: string;
  @ApiPropertyOptional({ description: 'When it happened on the phone (ISO)' })
  @IsOptional()
  @IsString()
  @MaxLength(40)
  at?: string;
  @ApiPropertyOptional({
    description:
      'Up to 6 short values, e.g. { "query": "upi refund", "results": 3 }. Long digit runs are removed.',
  })
  @IsOptional()
  @IsObject()
  props?: Record<string, unknown>;
}

export class EventBatchDto {
  @ApiPropertyOptional() @IsOptional() @IsUUID() deviceId?: string;
  @ApiProperty({ type: [EventDto] })
  @IsArray()
  @ArrayMaxSize(50)
  @ValidateNested({ each: true })
  @Type(() => EventDto)
  events!: EventDto[];
}

/** Keeps only short, plain values, and never anything that looks like a phone number or code. */
export function cleanProps(
  props: Record<string, unknown> | undefined,
): Prisma.InputJsonValue | typeof Prisma.DbNull {
  if (!props) return Prisma.DbNull;
  const out: Record<string, string | number | boolean> = {};
  for (const [k, v] of Object.entries(props).slice(0, 6)) {
    if (!/^[a-zA-Z_]{1,24}$/.test(k)) continue;
    if (typeof v === 'number' && Number.isFinite(v)) out[k] = v;
    else if (typeof v === 'boolean') out[k] = v;
    else if (typeof v === 'string') {
      const s = v
        .replace(/\d{4,}/g, '#')
        .replace(/\S+@\S+/g, '#')
        .replace(/\s+/g, ' ')
        .trim()
        .slice(0, 60);
      if (s) out[k] = s;
    }
  }
  return Object.keys(out).length ? out : Prisma.DbNull;
}

@ApiTags('events')
@ApiBearerAuth()
@Controller('v1/events')
@UseGuards(AuthGuard)
export class EventsController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly limiter: RateLimiter,
    private readonly clock: Clock,
  ) {}

  @Post()
  @HttpCode(202)
  @OptionalAuth()
  @ApiOperation({
    summary:
      'Usage events from the app, in batches of up to 50. Works for guests too.',
  })
  async record(
    @Body() dto: EventBatchDto,
    @Ip() ip: string,
    @CurrentUser() auth?: AuthUser,
  ) {
    await this.limiter.hit({
      key: `events:ip:${ip}`,
      max: 120,
      windowSec: 60,
      message: 'Too many events. Please slow down.',
    });
    const now = this.clock.now();
    const earliest = now.getTime() - 7 * 86_400_000;
    const latest = now.getTime() + 5 * 60_000;
    await this.prisma.event.createMany({
      data: dto.events.map((e) => {
        const t = e.at ? Date.parse(e.at) : NaN;
        return {
          name: e.name,
          deviceId: dto.deviceId ?? null,
          userId: auth?.userId ?? null,
          itemId: e.itemId ?? null,
          props: cleanProps(e.props),
          // Phone clocks can be wrong: keep times within the last week.
          at:
            Number.isFinite(t) && t >= earliest && t <= latest
              ? new Date(t)
              : now,
          receivedAt: now,
        };
      }),
    });
    return { accepted: dto.events.length };
  }
}

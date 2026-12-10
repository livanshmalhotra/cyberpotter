import { Controller, Get, Ip, Query, UseGuards } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';
import { AuthGuard, OptionalAuth } from '../../common/auth.guard';
import {
  INSTITUTE_CATEGORIES,
  type InstituteCategory,
} from '../../common/enums';
import { RateLimiter } from '../../common/rate-limiter';
import { InstitutesService } from './institutes.service';

export class SuggestQueryDto {
  @ApiProperty({
    description: 'What the user typed. Under 3 letters returns no suggestions.',
  })
  @IsString()
  @MaxLength(100)
  q!: string;

  @ApiProperty({ enum: INSTITUTE_CATEGORIES })
  @IsIn(INSTITUTE_CATEGORIES)
  category!: InstituteCategory;

  @ApiPropertyOptional({
    description:
      'One random token per search session (Google bills per session)',
  })
  @IsOptional()
  @IsString()
  @MaxLength(64)
  sessionToken?: string;
}

class SuggestionDto {
  @ApiProperty() placeId!: string;
  @ApiProperty() name!: string;
  @ApiPropertyOptional({ type: String, nullable: true }) city!: string | null;
  @ApiProperty({ enum: INSTITUTE_CATEGORIES }) category!: string;
}

class SuggestResponseDto {
  @ApiProperty({ type: [SuggestionDto] }) suggestions!: SuggestionDto[];
  @ApiProperty({
    enum: ['google', 'demo'],
    description: 'Show "powered by Google" when google',
  })
  source!: string;
}

@ApiTags('institutes')
@ApiBearerAuth()
@Controller('v1/institutes')
@UseGuards(AuthGuard)
export class InstitutesController {
  constructor(
    private readonly institutes: InstitutesService,
    private readonly limiter: RateLimiter,
  ) {}

  @Get('suggest')
  @OptionalAuth()
  @ApiOkResponse({ type: SuggestResponseDto })
  async suggest(
    @Query() query: SuggestQueryDto,
    @Ip() ip: string,
  ): Promise<SuggestResponseDto> {
    await this.limiter.hit({
      key: `inst:ip:${ip}`,
      max: 120,
      windowSec: 60,
      message: 'Searching too fast. Please wait a moment.',
    });
    const results = await this.institutes.suggest(
      query.q,
      query.category,
      query.sessionToken,
    );
    return {
      suggestions: results.map(({ placeId, name, city, category }) => ({
        placeId,
        name,
        city,
        category,
      })),
      source: this.institutes.source,
    };
  }
}

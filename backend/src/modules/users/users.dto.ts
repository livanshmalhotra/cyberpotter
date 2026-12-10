import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  Length,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import {
  AGE_BANDS,
  INSTITUTE_CATEGORIES,
  LANGUAGES,
  NOTIFICATION_FREQUENCIES,
  USER_TYPES,
} from '../../common/enums';

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

export class InstituteDto {
  @ApiProperty({ enum: INSTITUTE_CATEGORIES })
  category!: string;
  @ApiProperty() name!: string;
  @ApiPropertyOptional({ type: String, nullable: true }) city!: string | null;
  @ApiPropertyOptional({ type: String, nullable: true }) placeId!:
    string | null;
  @ApiProperty({
    description:
      'True when the user typed a name that was not in the suggestions',
  })
  custom!: boolean;
}

export class GuardianConsentStateDto {
  @ApiProperty({ description: 'True for under-18 age bands' })
  required!: boolean;
  @ApiProperty({ enum: ['none', 'pending', 'confirmed', 'withdrawn'] })
  status!: string;
  @ApiPropertyOptional({
    type: String,
    nullable: true,
    description: 'Masked guardian number',
  })
  guardianPhone!: string | null;
  @ApiPropertyOptional({ type: String, nullable: true }) confirmedAt!:
    string | null;
}

export class ProfileDto {
  @ApiProperty() id!: string;
  @ApiProperty() name!: string;
  @ApiProperty({ example: '+91 98••• ••210' }) phoneMasked!: string;
  @ApiPropertyOptional({ enum: USER_TYPES, nullable: true }) userType!:
    string | null;
  @ApiPropertyOptional({ enum: AGE_BANDS, nullable: true }) ageBand!:
    string | null;
  @ApiProperty({ enum: LANGUAGES }) language!: string;
  @ApiPropertyOptional({ enum: NOTIFICATION_FREQUENCIES, nullable: true })
  notifFrequency!: string | null;
  @ApiProperty() seniorMode!: boolean;
  @ApiProperty() textScale!: number;
  @ApiPropertyOptional({ type: String, nullable: true }) avatar!: string | null;
  @ApiProperty() avatarColor!: number;
  @ApiPropertyOptional({ type: InstituteDto, nullable: true })
  institute!: InstituteDto | null;
  @ApiProperty({ type: GuardianConsentStateDto })
  guardianConsent!: GuardianConsentStateDto;
  @ApiProperty({
    description: 'Name, institute, user type and age band are all set',
  })
  setupComplete!: boolean;
  @ApiProperty() createdAt!: string;
}

export class UpdateProfileDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Transform(trim)
  @MaxLength(80)
  name?: string;
  @ApiPropertyOptional({ enum: USER_TYPES })
  @IsOptional()
  @IsIn(USER_TYPES)
  userType?: string;
  @ApiPropertyOptional({ enum: AGE_BANDS })
  @IsOptional()
  @IsIn(AGE_BANDS)
  ageBand?: string;
  @ApiPropertyOptional({ enum: LANGUAGES })
  @IsOptional()
  @IsIn(LANGUAGES)
  language?: string;
  @ApiPropertyOptional({ enum: NOTIFICATION_FREQUENCIES })
  @IsOptional()
  @IsIn(NOTIFICATION_FREQUENCIES)
  notifFrequency?: string;
  @ApiPropertyOptional() @IsOptional() @IsBoolean() seniorMode?: boolean;
  @ApiPropertyOptional({ minimum: 0.9, maximum: 1.4 })
  @IsOptional()
  @IsNumber()
  @Min(0.9)
  @Max(1.4)
  textScale?: number;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(1, 16)
  avatar?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(31)
  avatarColor?: number;
}

export class SetInstituteDto {
  @ApiProperty({ enum: INSTITUTE_CATEGORIES })
  @IsIn(INSTITUTE_CATEGORIES)
  category!: string;
  @ApiPropertyOptional({
    description: 'From /v1/institutes/suggest. Leave out to save a typed name.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(300)
  placeId?: string;
  @ApiPropertyOptional({ description: 'Required when placeId is left out' })
  @IsOptional()
  @IsString()
  @Transform(trim)
  @MaxLength(120)
  name?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Transform(trim)
  @MaxLength(80)
  city?: string;
}

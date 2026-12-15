import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsBoolean,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  MaxLength,
} from 'class-validator';

export class UpdateProfileDto {
  @ApiPropertyOptional({ example: 'Alex' })
  @IsString()
  @MaxLength(120)
  @IsOptional()
  firstName?: string;

  @ApiPropertyOptional({ example: 'Morgan' })
  @IsString()
  @MaxLength(120)
  @IsOptional()
  lastName?: string;

  @ApiPropertyOptional({ example: 'Alex Morgan' })
  @IsString()
  @MaxLength(160)
  @IsOptional()
  displayName?: string;

  @ApiPropertyOptional({ description: 'UUID of uploaded profile photo in media table' })
  @IsUUID()
  @IsOptional()
  avatarMediaId?: string | null;

  @ApiPropertyOptional({
    description: 'Appearance, text size, regional units, clock/timezone settings',
  })
  @IsObject()
  @IsOptional()
  preferences?: Record<string, unknown>;

  @ApiPropertyOptional({
    description: 'Per-category notification opt-ins and quiet hours',
  })
  @IsObject()
  @IsOptional()
  notificationPrefs?: Record<string, unknown>;
}

export class DeleteAccountRequestDto {
  @ApiProperty({ description: 'Current password for explicit identity re-verification' })
  @IsString()
  @Length(1, 128)
  password!: string;

  @ApiProperty({
    description: 'Explicit acknowledgement that all personal, dog, session, and media data will be removed after the retention window.',
    example: true,
  })
  @IsBoolean()
  confirmPermanentDeletion!: boolean;
}

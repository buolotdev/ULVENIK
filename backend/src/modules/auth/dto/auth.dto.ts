import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { DevicePlatform } from '@prisma/client';
import {
  IsBoolean,
  IsEmail,
  IsEnum,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  MaxLength,
  MinLength,
} from 'class-validator';

export class DeviceMetadataDto {
  @ApiPropertyOptional({ description: 'Client-generated UUID for this device' })
  @IsUUID()
  @IsOptional()
  deviceId?: string;

  @ApiProperty({ example: 'iPhone 16 Pro' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  deviceName!: string;

  @ApiProperty({ enum: DevicePlatform, example: DevicePlatform.IOS })
  @IsEnum(DevicePlatform)
  platform!: DevicePlatform;

  @ApiPropertyOptional({ example: '1.0.0+1' })
  @IsString()
  @MaxLength(40)
  @IsOptional()
  appVersion?: string;

  @ApiPropertyOptional({ description: 'Optional FCM/APNs push registration token for this device' })
  @IsString()
  @MaxLength(4096)
  @IsOptional()
  pushToken?: string;
}

export class RegisterDto extends DeviceMetadataDto {
  @ApiProperty({ example: 'handler@ulvenik.com' })
  @IsEmail()
  @MaxLength(255)
  email!: string;

  @ApiProperty({
    minLength: 8,
    maxLength: 128,
    description:
      'Must be 8-128 characters with uppercase, lowercase, number, and special character.',
    example: 'Ulvenik#2026',
  })
  @IsString()
  @Length(8, 128)
  password!: string;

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
}

export class LoginDto extends DeviceMetadataDto {
  @ApiProperty({ example: 'handler@ulvenik.com' })
  @IsEmail()
  @MaxLength(255)
  email!: string;

  @ApiProperty({ example: 'Ulvenik#2026' })
  @IsString()
  @Length(1, 128)
  password!: string;

  @ApiPropertyOptional({
    description: '6-digit TOTP code when 2FA is enabled on the account',
  })
  @IsString()
  @MaxLength(12)
  @IsOptional()
  totpCode?: string;

  @ApiPropertyOptional({
    description: 'Single-use recovery code when 2FA is enabled',
  })
  @IsString()
  @MaxLength(20)
  @IsOptional()
  recoveryCode?: string;

  @ApiPropertyOptional({
    description: 'Mark this device as trusted for future 2FA logins',
  })
  @IsBoolean()
  @IsOptional()
  trustDevice?: boolean;
}

export class AppleSignInDto extends DeviceMetadataDto {
  @ApiProperty({ description: 'Apple Sign-In JWT identity token' })
  @IsString()
  @MinLength(20)
  identityToken!: string;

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
}

export class GoogleSignInDto extends DeviceMetadataDto {
  @ApiProperty({ description: 'Google Sign-In OIDC ID token JWT' })
  @IsString()
  @MinLength(20)
  idToken!: string;
}

export class FirebaseSignInDto extends DeviceMetadataDto {
  @ApiProperty({
    description:
      'Firebase Authentication ID token (supports Google, Apple, or email sign-in via Spark/Blaze)',
  })
  @IsString()
  @MinLength(16)
  idToken!: string;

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
}

export class ChangeEmailRequestDto {
  @ApiProperty({ example: 'new-handler@ulvenik.com' })
  @IsEmail()
  @MaxLength(255)
  newEmail!: string;

  @ApiPropertyOptional({ description: 'Current password confirmation (required for password accounts)' })
  @IsString()
  @Length(1, 128)
  @IsOptional()
  currentPassword?: string;
}

export class ConfirmEmailChangeDto {
  @ApiProperty({ description: 'Email change verification token sent to the new address' })
  @IsString()
  @MinLength(16)
  token!: string;
}

export class UpdatePushTokenDto {
  @ApiPropertyOptional({ description: 'FCM/APNs device push token (null/empty to clear)', nullable: true })
  @IsString()
  @MaxLength(4096)
  @IsOptional()
  pushToken?: string | null;
}

export class RefreshTokenDto {
  @ApiProperty()
  @IsString()
  @MinLength(20)
  refreshToken!: string;
}

export class VerifyEmailDto {
  @ApiProperty()
  @IsString()
  @MinLength(16)
  token!: string;
}

export class ForgotPasswordDto {
  @ApiProperty({ example: 'handler@ulvenik.com' })
  @IsEmail()
  @MaxLength(255)
  email!: string;
}

export class ResetPasswordDto {
  @ApiProperty()
  @IsString()
  @MinLength(16)
  token!: string;

  @ApiProperty({ minLength: 8, maxLength: 128 })
  @IsString()
  @Length(8, 128)
  newPassword!: string;
}

export class ChangePasswordDto {
  @ApiProperty()
  @IsString()
  @Length(1, 128)
  currentPassword!: string;

  @ApiProperty({ minLength: 8, maxLength: 128 })
  @IsString()
  @Length(8, 128)
  newPassword!: string;
}

export class Enable2faDto {
  @ApiProperty({ example: '123456' })
  @IsString()
  @Length(6, 8)
  totpCode!: string;
}

export class Disable2faDto {
  @ApiProperty({ description: 'Current password confirmation' })
  @IsString()
  @Length(1, 128)
  currentPassword!: string;

  @ApiPropertyOptional({ example: '123456' })
  @IsString()
  @MaxLength(12)
  @IsOptional()
  totpCode?: string;

  @ApiPropertyOptional({ example: 'ABCD-1234' })
  @IsString()
  @MaxLength(20)
  @IsOptional()
  recoveryCode?: string;
}

export class RegenerateRecoveryCodesDto {
  @ApiProperty({ description: 'Current password confirmation' })
  @IsString()
  @Length(1, 128)
  currentPassword!: string;

  @ApiProperty({ example: '123456' })
  @IsString()
  @Length(6, 8)
  totpCode!: string;
}

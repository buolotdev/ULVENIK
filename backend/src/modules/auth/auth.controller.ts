import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { Public } from '../../common/auth/public.decorator';
import { AuthService } from './auth.service';
import {
  AppleSignInDto,
  ChangeEmailRequestDto,
  ChangePasswordDto,
  ConfirmEmailChangeDto,
  Disable2faDto,
  Enable2faDto,
  FirebaseSignInDto,
  ForgotPasswordDto,
  GoogleSignInDto,
  LoginDto,
  RefreshTokenDto,
  RegenerateRecoveryCodesDto,
  RegisterDto,
  ResetPasswordDto,
  UpdatePushTokenDto,
  VerifyEmailDto,
} from './dto/auth.dto';

@ApiTags('Authentication & Devices')
@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Public()
  @Post('register')
  @Throttle({ default: { limit: 10, ttl: 60000 } })
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Register a new account with email and password' })
  register(@Body() dto: RegisterDto, @Ip() ip: string) {
    return this.authService.register(dto, ip);
  }

  @Public()
  @Post('login')
  @Throttle({ default: { limit: 10, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Sign in with email/password (supports optional 2FA TOTP/recovery code)',
  })
  login(@Body() dto: LoginDto, @Ip() ip: string) {
    return this.authService.login(dto, ip);
  }

  @Public()
  @Post('apple')
  @Throttle({ default: { limit: 15, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Sign in or register using Sign in with Apple' })
  signInWithApple(@Body() dto: AppleSignInDto, @Ip() ip: string) {
    return this.authService.signInWithApple(dto, ip);
  }

  @Public()
  @Post('google')
  @Throttle({ default: { limit: 15, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Sign in or register using Google Sign-In OIDC ID token' })
  signInWithGoogle(@Body() dto: GoogleSignInDto, @Ip() ip: string) {
    return this.authService.signInWithGoogle(dto, ip);
  }

  @Public()
  @Post('firebase')
  @Throttle({ default: { limit: 15, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary:
      'Unified sign in / registration using a Firebase Auth ID token (Google & Apple)',
  })
  signInWithFirebase(@Body() dto: FirebaseSignInDto, @Ip() ip: string) {
    return this.authService.signInWithFirebase(dto, ip);
  }

  @Public()
  @Post('refresh')
  @Throttle({ default: { limit: 30, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Rotate refresh token and issue new access/refresh token pair',
  })
  refresh(@Body() dto: RefreshTokenDto, @Ip() ip: string) {
    return this.authService.refresh(dto, ip);
  }

  @Post('logout')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Sign out and revoke the current device session' })
  logout(@CurrentUser() user: AuthenticatedUser, @Ip() ip: string) {
    return this.authService.logout(user, ip);
  }

  @Public()
  @Post('verify-email')
  @Throttle({ default: { limit: 15, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Verify account email using expiring token' })
  verifyEmail(@Body() dto: VerifyEmailDto) {
    return this.authService.verifyEmail(dto);
  }

  @Post('resend-verification')
  @ApiBearerAuth('access-token')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Resend email verification link' })
  resendVerification(@CurrentUser() user: AuthenticatedUser) {
    return this.authService.resendVerification(user);
  }

  @Public()
  @Post('forgot-password')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Request an expiring password reset email' })
  forgotPassword(@Body() dto: ForgotPasswordDto, @Ip() ip: string) {
    return this.authService.forgotPassword(dto, ip);
  }

  @Public()
  @Post('reset-password')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Complete password reset and revoke all existing device sessions',
  })
  resetPassword(@Body() dto: ResetPasswordDto, @Ip() ip: string) {
    return this.authService.resetPassword(dto, ip);
  }

  @Post('change-password')
  @ApiBearerAuth('access-token')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Change current password and revoke all other connected devices',
  })
  changePassword(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: ChangePasswordDto,
    @Ip() ip: string,
  ) {
    return this.authService.changePassword(user, dto, ip);
  }

  @Post('change-email')
  @ApiBearerAuth('access-token')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Request an expiring verification token to change account email address',
  })
  requestEmailChange(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: ChangeEmailRequestDto,
    @Ip() ip: string,
  ) {
    return this.authService.requestEmailChange(user, dto, ip);
  }

  @Public()
  @Post('change-email/confirm')
  @Throttle({ default: { limit: 10, ttl: 60000 } })
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Confirm new email address using expiring email-change token',
  })
  confirmEmailChange(@Body() dto: ConfirmEmailChangeDto, @Ip() ip: string) {
    return this.authService.confirmEmailChange(dto, ip);
  }

  // ── Connected / Trusted Devices ───────────────────────────────────────────

  @Get('devices')
  @ApiBearerAuth('access-token')
  @ApiOperation({ summary: 'List active connected devices for this account' })
  listDevices(@CurrentUser() user: AuthenticatedUser) {
    return this.authService.listDevices(user);
  }

  @Patch('devices/current/push-token')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Register or clear FCM/APNs push token for the current device' })
  updateCurrentPushToken(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: UpdatePushTokenDto,
  ) {
    return this.authService.updateCurrentPushToken(user, dto);
  }

  @Delete('devices/:deviceId')
  @ApiBearerAuth('access-token')
  @ApiOperation({
    summary:
      'Immediately revoke another connected device and invalidate its tokens',
  })
  revokeDevice(
    @CurrentUser() user: AuthenticatedUser,
    @Param('deviceId', ParseUUIDPipe) deviceId: string,
    @Ip() ip: string,
  ) {
    return this.authService.revokeDevice(user, deviceId, ip);
  }

  // ── Two-Factor Authentication (TOTP) ──────────────────────────────────────

  @Post('2fa/setup')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Generate encrypted TOTP secret and otpauth URI' })
  setup2fa(@CurrentUser() user: AuthenticatedUser) {
    return this.authService.setup2fa(user);
  }

  @Post('2fa/enable')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Verify 6-digit TOTP code, enable 2FA, and return 10 recovery codes',
  })
  enable2fa(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: Enable2faDto,
    @Ip() ip: string,
  ) {
    return this.authService.enable2fa(user, dto, ip);
  }

  @Post('2fa/disable')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Disable 2FA after password and TOTP/recovery confirmation',
  })
  disable2fa(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: Disable2faDto,
    @Ip() ip: string,
  ) {
    return this.authService.disable2fa(user, dto, ip);
  }

  @Post('2fa/recovery-codes/regenerate')
  @ApiBearerAuth('access-token')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Atomically regenerate 10 single-use 2FA recovery codes',
  })
  regenerateRecoveryCodes(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: RegenerateRecoveryCodesDto,
    @Ip() ip: string,
  ) {
    return this.authService.regenerateRecoveryCodes(user, dto, ip);
  }
}

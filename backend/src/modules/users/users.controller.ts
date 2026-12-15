import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Patch,
  Post,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { DeleteAccountRequestDto, UpdateProfileDto } from './dto/user.dto';
import { UsersService } from './users.service';

@ApiTags('Users & Account Rights')
@ApiBearerAuth('access-token')
@Controller('users')
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

  @Get('me')
  @ApiOperation({
    summary: 'Retrieve current authenticated user profile, settings, and entitlements',
  })
  getMe(@CurrentUser() user: AuthenticatedUser) {
    return this.usersService.getMe(user);
  }

  @Patch('me')
  @ApiOperation({
    summary: 'Update user profile, appearance/regional preferences, and notification settings',
  })
  updateMe(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: UpdateProfileDto,
  ) {
    return this.usersService.updateMe(user, dto);
  }

  @Post('me/delete-request')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary:
      'Request permanent account deletion (requires re-verification; enters 30-day soft-delete retention window)',
  })
  requestAccountDeletion(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: DeleteAccountRequestDto,
    @Ip() ip: string,
  ) {
    return this.usersService.requestAccountDeletion(user, dto, ip);
  }
}

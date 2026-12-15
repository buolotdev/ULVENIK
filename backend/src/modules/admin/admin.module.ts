import {
  Body,
  Controller,
  Delete,
  Get,
  Injectable,
  Module,
  NotFoundException,
  Param,
  ParseUUIDPipe,
  Patch,
  Put,
  Query,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { AccountRole, ConflictStatus, ExportJobStatus, Prisma } from '@prisma/client';
import {
  IsBoolean,
  IsEnum,
  IsObject,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';
import { AuditService } from '../../common/audit/audit.service';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { Roles } from '../../common/auth/permissions.decorator';
import {
  buildPaginatedResult,
  PaginationQueryDto,
} from '../../common/dto/pagination.dto';
import { PrismaService } from '../../database/prisma.service';

export class UpsertFeatureFlagDto {
  @ApiProperty({ example: 'two_factor_auth_ui' })
  @IsString()
  @MinLength(2)
  @MaxLength(120)
  key!: string;

  @ApiPropertyOptional()
  @IsString()
  @MaxLength(1000)
  @IsOptional()
  description?: string;

  @ApiProperty({ example: false })
  @IsBoolean()
  enabled!: boolean;

  @ApiPropertyOptional({ description: 'Optional rollout rules (e.g., beta roles)' })
  @IsObject()
  @IsOptional()
  rules?: Record<string, unknown>;
}

export class UpdateUserRoleDto {
  @ApiProperty({ enum: AccountRole })
  @IsEnum(AccountRole)
  role!: AccountRole;
}

@Injectable()
export class AdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
  ) {}

  async listRuntimeFlags(user: AuthenticatedUser) {
    const flags = await this.prisma.featureFlag.findMany({
      orderBy: { key: 'asc' },
    });

    return flags.map((flag) => {
      const rules = (flag.rules as Record<string, unknown>) ?? {};
      const allowedRoles = Array.isArray(rules.roles)
        ? (rules.roles as string[])
        : null;
      const effectiveEnabled =
        flag.enabled && (!allowedRoles || allowedRoles.includes(user.role));

      return {
        key: flag.key,
        enabled: effectiveEnabled,
      };
    });
  }

  /**
   * Privacy-respecting user directory (Backend Part 5 p. 9 & Part 7):
   * NEVER exposes password hashes, TOTP secrets, private notes, or raw health records.
   */
  async listUsers(query: PaginationQueryDto) {
    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.account.findMany({
        select: {
          id: true,
          email: true,
          emailVerified: true,
          displayName: true,
          role: true,
          totpEnabled: true,
          isDeleted: true,
          lastLoginAt: true,
          createdAt: true,
        },
        orderBy: { createdAt: 'desc' },
        skip,
        take: query.limit,
      }),
      this.prisma.account.count(),
    ]);

    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async updateUserRole(
    admin: AuthenticatedUser,
    targetUserId: string,
    dto: UpdateUserRoleDto,
  ) {
    const existing = await this.prisma.account.findUnique({
      where: { id: targetUserId },
      select: { id: true, role: true },
    });
    if (!existing) {
      throw new NotFoundException({
        error_code: 'ACCOUNT_NOT_FOUND',
        message: 'Target account not found.',
      });
    }

    const updated = await this.prisma.account.update({
      where: { id: existing.id },
      data: { role: dto.role },
      select: { id: true, email: true, role: true, updatedAt: true },
    });

    await this.audit.record({
      actorUserId: admin.userId,
      actorRole: admin.role,
      action: 'ADMIN_USER_ROLE_UPDATED',
      resourceType: 'account',
      resourceId: existing.id,
      metadata: { from: existing.role, to: dto.role },
    });

    return updated;
  }

  async listAllFeatureFlags() {
    return this.prisma.featureFlag.findMany({ orderBy: { key: 'asc' } });
  }

  async upsertFeatureFlag(admin: AuthenticatedUser, dto: UpsertFeatureFlagDto) {
    const flag = await this.prisma.featureFlag.upsert({
      where: { key: dto.key.trim() },
      create: {
        key: dto.key.trim(),
        description: dto.description?.trim() ?? '',
        enabled: dto.enabled,
        rules: (dto.rules ?? {}) as Prisma.InputJsonValue,
      },
      update: {
        description: dto.description?.trim(),
        enabled: dto.enabled,
        rules: dto.rules ? (dto.rules as Prisma.InputJsonValue) : undefined,
      },
    });

    await this.audit.record({
      actorUserId: admin.userId,
      actorRole: admin.role,
      action: 'ADMIN_FEATURE_FLAG_UPDATED',
      resourceType: 'feature_flag',
      metadata: { key: flag.key, enabled: flag.enabled },
    });

    return flag;
  }

  async deleteFeatureFlag(admin: AuthenticatedUser, key: string) {
    await this.prisma.featureFlag.deleteMany({ where: { key } });
    await this.audit.record({
      actorUserId: admin.userId,
      actorRole: admin.role,
      action: 'ADMIN_FEATURE_FLAG_DELETED',
      resourceType: 'feature_flag',
      metadata: { key },
    });
    return { deleted: true, key };
  }

  async listAuditLogs(query: PaginationQueryDto) {
    const skip = (query.page - 1) * query.limit;
    const [items, total] = await Promise.all([
      this.prisma.auditLog.findMany({
        orderBy: { createdAt: 'desc' },
        skip,
        take: query.limit,
      }),
      this.prisma.auditLog.count(),
    ]);
    return buildPaginatedResult(items, total, query.page, query.limit);
  }

  async getSystemOverview() {
    const [
      totalUsers,
      activeDevices,
      openSyncConflicts,
      failedExports,
      totalDogs,
      totalSessions,
    ] = await Promise.all([
      this.prisma.account.count({ where: { isDeleted: false } }),
      this.prisma.trustedDevice.count({ where: { isRevoked: false } }),
      this.prisma.syncConflict.count({ where: { status: ConflictStatus.OPEN } }),
      this.prisma.dataExportJob.count({
        where: { status: ExportJobStatus.FAILED },
      }),
      this.prisma.dog.count({ where: { isDeleted: false } }),
      this.prisma.session.count({ where: { isDeleted: false } }),
    ]);

    return {
      total_users: totalUsers,
      active_devices: activeDevices,
      total_dogs: totalDogs,
      total_sessions: totalSessions,
      open_sync_conflicts: openSyncConflicts,
      failed_exports: failedExports,
      observed_at: new Date().toISOString(),
    };
  }
}

@ApiTags('Runtime Feature Flags')
@ApiBearerAuth('access-token')
@Controller('feature-flags')
export class FeatureFlagsController {
  constructor(private readonly adminService: AdminService) {}

  @Get()
  @ApiOperation({ summary: 'Retrieve evaluated runtime feature flags for the current user' })
  list(@CurrentUser() user: AuthenticatedUser) {
    return this.adminService.listRuntimeFlags(user);
  }
}

@ApiTags('Administration Portal (RBAC ADMIN Only)')
@ApiBearerAuth('access-token')
@Roles(AccountRole.ADMIN)
@Controller('admin')
export class AdminController {
  constructor(private readonly adminService: AdminService) {}

  @Get('system-overview')
  @ApiOperation({ summary: 'Sanitized platform health & operational metrics' })
  overview() {
    return this.adminService.getSystemOverview();
  }

  @Get('users')
  @ApiOperation({ summary: 'Privacy-respecting user management directory' })
  listUsers(@Query() query: PaginationQueryDto) {
    return this.adminService.listUsers(query);
  }

  @Patch('users/:id/role')
  @ApiOperation({ summary: 'Update a user account role (audit-logged)' })
  updateRole(
    @CurrentUser() admin: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateUserRoleDto,
  ) {
    return this.adminService.updateUserRole(admin, id, dto);
  }

  @Get('feature-flags')
  @ApiOperation({ summary: 'List all feature flag definitions' })
  listFlags() {
    return this.adminService.listAllFeatureFlags();
  }

  @Put('feature-flags')
  @ApiOperation({ summary: 'Create or toggle a runtime feature flag' })
  upsertFlag(
    @CurrentUser() admin: AuthenticatedUser,
    @Body() dto: UpsertFeatureFlagDto,
  ) {
    return this.adminService.upsertFeatureFlag(admin, dto);
  }

  @Delete('feature-flags/:key')
  @ApiOperation({ summary: 'Delete a feature flag' })
  deleteFlag(
    @CurrentUser() admin: AuthenticatedUser,
    @Param('key') key: string,
  ) {
    return this.adminService.deleteFeatureFlag(admin, key);
  }

  @Get('audit-logs')
  @ApiOperation({ summary: 'Read-only paginated view of immutable append-only audit logs' })
  listAuditLogs(@Query() query: PaginationQueryDto) {
    return this.adminService.listAuditLogs(query);
  }
}

@Module({
  controllers: [FeatureFlagsController, AdminController],
  providers: [AdminService],
  exports: [AdminService],
})
export class AdminModule {}

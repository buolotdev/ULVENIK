import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Put,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { EntitlementTier } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { RequireEntitlement } from '../../common/auth/permissions.decorator';
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import {
  CreateHomeworkDto,
  CreateTrainerClientDto,
  CreateTrainerNoteDto,
  LinkClientDogAccessDto,
  ListTrainerQueryDto,
  UpdateHomeworkDto,
  UpdateTrainerClientDto,
  UpsertTrainerProfileDto,
} from './dto/trainer.dto';
import { TrainerService } from './trainer.service';

@ApiTags('Trainer Pack (Subscription-Gated)')
@ApiBearerAuth('access-token')
@RequireEntitlement(EntitlementTier.TRAINER_PACK)
@Controller('trainer')
export class TrainerController {
  constructor(private readonly trainerService: TrainerService) {}

  @Get('profile')
  @ApiOperation({ summary: 'Get trainer business identity profile' })
  getProfile(@CurrentUser() user: AuthenticatedUser) {
    return this.trainerService.getProfile(user);
  }

  @Put('profile')
  @ApiOperation({ summary: 'Create or update trainer business identity profile' })
  upsertProfile(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: UpsertTrainerProfileDto,
  ) {
    return this.trainerService.upsertProfile(user, dto);
  }

  @Get('clients')
  @ApiOperation({ summary: 'List trainer clients with linked dogs & access grants' })
  listClients(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListTrainerQueryDto,
  ) {
    return this.trainerService.listClients(user, query);
  }

  @Post('clients')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a trainer client' })
  createClient(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateTrainerClientDto,
  ) {
    return this.trainerService.createClient(user, dto);
  }

  @Patch('clients/:id')
  @ApiOperation({ summary: 'Update a trainer client' })
  updateClient(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateTrainerClientDto,
  ) {
    return this.trainerService.updateClient(user, id, dto);
  }

  @Patch('clients/:id/archive')
  @ApiOperation({ summary: 'Archive or restore a trainer client' })
  archiveClient(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ArchiveToggleDto,
  ) {
    return this.trainerService.archiveClient(user, id, dto);
  }

  @Delete('clients/:id')
  @ApiOperation({ summary: 'Soft-delete a trainer client' })
  deleteClient(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.trainerService.deleteClient(user, id);
  }

  @Put('clients/:clientId/dogs')
  @ApiOperation({
    summary:
      'Link an existing Dog to a Trainer Client with AccessGrant permissions (never duplicates Dog rows)',
  })
  upsertClientDogAccess(
    @CurrentUser() user: AuthenticatedUser,
    @Param('clientId', ParseUUIDPipe) clientId: string,
    @Body() dto: LinkClientDogAccessDto,
  ) {
    return this.trainerService.upsertClientDogAccess(user, clientId, dto);
  }

  @Get('homeworks')
  @ApiOperation({ summary: 'List client homework assignments' })
  listHomeworks(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListTrainerQueryDto,
  ) {
    return this.trainerService.listHomeworks(user, query);
  }

  @Post('homeworks')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Assign or draft homework for a client' })
  createHomework(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateHomeworkDto,
  ) {
    return this.trainerService.createHomework(user, dto);
  }

  @Patch('homeworks/:id')
  @ApiOperation({ summary: 'Update homework instructions or progress' })
  updateHomework(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateHomeworkDto,
  ) {
    return this.trainerService.updateHomework(user, id, dto);
  }

  @Delete('homeworks/:id')
  @ApiOperation({ summary: 'Soft-delete homework' })
  deleteHomework(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.trainerService.deleteHomework(user, id);
  }

  @Get('notes')
  @ApiOperation({ summary: 'List strictly private trainer notes' })
  listNotes(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListTrainerQueryDto,
  ) {
    return this.trainerService.listNotes(user, query);
  }

  @Post('notes')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a private trainer note' })
  createNote(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateTrainerNoteDto,
  ) {
    return this.trainerService.createNote(user, dto);
  }

  @Delete('notes/:id')
  @ApiOperation({ summary: 'Soft-delete a private trainer note' })
  deleteNote(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.trainerService.deleteNote(user, id);
  }

  @Get('reports')
  @ApiOperation({ summary: 'Generate trainer dashboard & homework progress report' })
  getReports(@CurrentUser() user: AuthenticatedUser) {
    return this.trainerService.getReports(user);
  }
}

@ApiTags('Trainer Client Sharing')
@ApiBearerAuth('access-token')
@Controller('trainer/shared')
export class TrainerSharedController {
  constructor(private readonly trainerService: TrainerService) {}

  @Get('dogs')
  @ApiOperation({ summary: 'List dogs shared with the signed-in client via ClientDogAccess' })
  listSharedDogs(@CurrentUser() user: AuthenticatedUser) {
    return this.trainerService.listSharedDogsForClient(user);
  }

  @Get('dogs/:dogId')
  @ApiOperation({ summary: 'Read shared dog summary & grant-filtered records for client' })
  getSharedDogDetail(
    @CurrentUser() user: AuthenticatedUser,
    @Param('dogId', ParseUUIDPipe) dogId: string,
  ) {
    return this.trainerService.getSharedDogForClient(user, dogId);
  }

  @Get('homeworks')
  @ApiOperation({ summary: 'List homework assigned by trainers to the signed-in client' })
  listSharedHomeworks(@CurrentUser() user: AuthenticatedUser) {
    return this.trainerService.listSharedHomeworksForClient(user);
  }
}

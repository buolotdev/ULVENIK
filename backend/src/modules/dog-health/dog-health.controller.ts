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
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { DogHealthService } from './dog-health.service';
import {
  CreateHealthRecordDto,
  CreateHealthReminderDto,
  ListHealthRecordsQueryDto,
  ListHealthRemindersQueryDto,
  UpdateHealthRecordDto,
  UpdateHealthReminderDto,
} from './dto/dog-health.dto';

@ApiTags('Health Records & Reminders')
@ApiBearerAuth('access-token')
@Controller('health')
export class DogHealthController {
  constructor(private readonly dogHealthService: DogHealthService) {}

  @Get('records')
  @ApiOperation({ summary: 'List health records (weight, BCS, meds, vaccines, vet, etc.)' })
  listRecords(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListHealthRecordsQueryDto,
  ) {
    return this.dogHealthService.listRecords(user, query);
  }

  @Get('records/:id')
  @ApiOperation({ summary: 'Get a single health record' })
  getRecord(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.dogHealthService.getRecord(user, id);
  }

  @Post('records')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a health record' })
  createRecord(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateHealthRecordDto,
  ) {
    return this.dogHealthService.createRecord(user, dto);
  }

  @Patch('records/:id')
  @ApiOperation({ summary: 'Update a health record' })
  updateRecord(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateHealthRecordDto,
  ) {
    return this.dogHealthService.updateRecord(user, id, dto);
  }

  @Delete('records/:id')
  @ApiOperation({ summary: 'Soft-delete a health record' })
  deleteRecord(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.dogHealthService.deleteRecord(user, id);
  }

  @Get('reminders')
  @ApiOperation({ summary: 'List health reminders (supports upcoming/overdue/completed buckets)' })
  listReminders(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListHealthRemindersQueryDto,
  ) {
    return this.dogHealthService.listReminders(user, query);
  }

  @Get('reminders/:id')
  @ApiOperation({ summary: 'Get a single health reminder' })
  getReminder(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.dogHealthService.getReminder(user, id);
  }

  @Post('reminders')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a health reminder' })
  createReminder(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateHealthReminderDto,
  ) {
    return this.dogHealthService.createReminder(user, dto);
  }

  @Patch('reminders/:id')
  @ApiOperation({ summary: 'Update or complete a health reminder' })
  updateReminder(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateHealthReminderDto,
  ) {
    return this.dogHealthService.updateReminder(user, id, dto);
  }

  @Delete('reminders/:id')
  @ApiOperation({ summary: 'Soft-delete a health reminder' })
  deleteReminder(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.dogHealthService.deleteReminder(user, id);
  }
}

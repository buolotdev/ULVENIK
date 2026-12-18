import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { PaginationQueryDto } from '../../common/dto/pagination.dto';
import { CreateExportJobDto } from './dto/export.dto';
import { ExportsService } from './exports.service';

@ApiTags('Async Data Export Engine')
@ApiBearerAuth('access-token')
@Controller('exports')
export class ExportsController {
  constructor(private readonly exportsService: ExportsService) {}

  @Post()
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @HttpCode(HttpStatus.ACCEPTED)
  @ApiOperation({
    summary:
      'Request an asynchronous data export (25 categories, PDF/CSV/JSON/ZIP, optional one-time AES-256 encryption)',
  })
  createJob(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateExportJobDto,
    @Ip() ip: string,
  ) {
    return this.exportsService.createJob(user, dto, ip);
  }

  @Get()
  @ApiOperation({ summary: 'List export history and status for the current account' })
  listJobs(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: PaginationQueryDto,
  ) {
    return this.exportsService.listJobs(user, query);
  }

  @Post(':id/cancel')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Cancel an in-flight queued or processing export job' })
  cancelJob(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.exportsService.cancelJob(user, id);
  }

  @Get(':id/download')
  @ApiOperation({
    summary: 'Get a short-lived private pre-signed download link for a completed export',
  })
  getDownloadUrl(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.exportsService.getDownloadUrl(user, id);
  }
}

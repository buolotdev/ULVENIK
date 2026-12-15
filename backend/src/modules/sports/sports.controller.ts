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
import { EntitlementTier } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { RequireEntitlement } from '../../common/auth/permissions.decorator';
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import {
  CreateCompetitionAwardDto,
  CreateCompetitionDto,
  CreateSportDto,
  ListSportsQueryDto,
  UpdateCompetitionDto,
  UpdateSportDto,
} from './dto/sport.dto';
import { SportsService } from './sports.service';

@ApiTags('Sport Pack (Subscription-Gated)')
@ApiBearerAuth('access-token')
@RequireEntitlement(EntitlementTier.SPORT_PACK)
@Controller('sports')
export class SportsController {
  constructor(private readonly sportsService: SportsService) {}

  @Get()
  @ApiOperation({ summary: 'List user-created sports' })
  listSports(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListSportsQueryDto,
  ) {
    return this.sportsService.listSports(user, query);
  }

  @Post()
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a custom sport' })
  createSport(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateSportDto,
  ) {
    return this.sportsService.createSport(user, dto);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update a sport' })
  updateSport(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateSportDto,
  ) {
    return this.sportsService.updateSport(user, id, dto);
  }

  @Patch(':id/archive')
  @ApiOperation({ summary: 'Archive or restore a sport' })
  archiveSport(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ArchiveToggleDto,
  ) {
    return this.sportsService.archiveSport(user, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Soft-delete a sport (preserves historical sessions & qualifications)' })
  deleteSport(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.sportsService.deleteSport(user, id);
  }

  @Post(':id/dogs/:dogId')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Link a dog to a sport' })
  linkDog(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('dogId', ParseUUIDPipe) dogId: string,
  ) {
    return this.sportsService.linkDog(user, id, dogId);
  }

  @Delete(':id/dogs/:dogId')
  @ApiOperation({ summary: 'Unlink a dog from a sport' })
  unlinkDog(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('dogId', ParseUUIDPipe) dogId: string,
  ) {
    return this.sportsService.unlinkDog(user, id, dogId);
  }

  @Get('competitions')
  @ApiOperation({ summary: 'List competitions and results' })
  listCompetitions(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListSportsQueryDto,
  ) {
    return this.sportsService.listCompetitions(user, query);
  }

  @Post('competitions')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a competition record' })
  createCompetition(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateCompetitionDto,
  ) {
    return this.sportsService.createCompetition(user, dto);
  }

  @Patch('competitions/:id')
  @ApiOperation({ summary: 'Update a competition record or results' })
  updateCompetition(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateCompetitionDto,
  ) {
    return this.sportsService.updateCompetition(user, id, dto);
  }

  @Delete('competitions/:id')
  @ApiOperation({ summary: 'Soft-delete a competition (preserves qualifications/titles)' })
  deleteCompetition(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.sportsService.deleteCompetition(user, id);
  }

  @Get('awards')
  @ApiOperation({ summary: 'List qualifications, titles, and awards' })
  listAwards(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListSportsQueryDto,
  ) {
    return this.sportsService.listAwards(user, query);
  }

  @Post('awards')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Record a qualification, title, or award' })
  createAward(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateCompetitionAwardDto,
  ) {
    return this.sportsService.createAward(user, dto);
  }

  @Delete('awards/:id')
  @ApiOperation({ summary: 'Soft-delete a qualification, title, or award' })
  deleteAward(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.sportsService.deleteAward(user, id);
  }
}

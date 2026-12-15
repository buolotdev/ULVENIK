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
import { ArchiveToggleDto } from '../../common/dto/filter-query.dto';
import { DogsService } from './dogs.service';
import { CreateDogDto, ListDogsQueryDto, UpdateDogDto } from './dto/dog.dto';

@ApiTags('Dogs')
@ApiBearerAuth('access-token')
@Controller('dogs')
export class DogsController {
  constructor(private readonly dogsService: DogsService) {}

  @Get()
  @ApiOperation({ summary: 'List dogs with pagination, search, archive filter, and sorting' })
  list(@CurrentUser() user: AuthenticatedUser, @Query() query: ListDogsQueryDto) {
    return this.dogsService.list(user, query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'Get a single dog profile by UUID' })
  getById(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.dogsService.getById(user, id);
  }

  @Post()
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a dog profile (supports offline client UUID)' })
  create(@CurrentUser() user: AuthenticatedUser, @Body() dto: CreateDogDto) {
    return this.dogsService.create(user, dto);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update a dog profile with optional optimistic lock check' })
  update(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateDogDto,
  ) {
    return this.dogsService.update(user, id, dto);
  }

  @Patch(':id/archive')
  @ApiOperation({ summary: 'Archive or restore a dog profile (preserves history & stats)' })
  toggleArchive(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ArchiveToggleDto,
  ) {
    return this.dogsService.toggleArchive(user, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Soft-delete a dog profile (propagates across synced devices)' })
  softDelete(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.dogsService.softDelete(user, id);
  }
}

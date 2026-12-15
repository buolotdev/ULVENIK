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
import {
  CreateLibraryItemDto,
  ListLibraryQueryDto,
  UpdateLibraryItemDto,
} from './dto/library.dto';
import { LibraryService } from './library.service';

@ApiTags('Equipment & Rewards Library')
@ApiBearerAuth('access-token')
@Controller('library')
export class LibraryController {
  constructor(private readonly libraryService: LibraryService) {}

  @Get()
  @ApiOperation({ summary: 'List user-created equipment and rewards' })
  list(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListLibraryQueryDto,
  ) {
    return this.libraryService.list(user, query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'Get a single library item by UUID' })
  getById(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.libraryService.getById(user, id);
  }

  @Post()
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a custom equipment or reward item' })
  create(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateLibraryItemDto,
  ) {
    return this.libraryService.create(user, dto);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update a library item' })
  update(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateLibraryItemDto,
  ) {
    return this.libraryService.update(user, id, dto);
  }

  @Patch(':id/archive')
  @ApiOperation({ summary: 'Archive or restore a library item (preserves past sessions)' })
  toggleArchive(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ArchiveToggleDto,
  ) {
    return this.libraryService.toggleArchive(user, id, dto);
  }

  @Delete(':id')
  @ApiOperation({ summary: 'Soft-delete a library item (preserves historical sessions)' })
  softDelete(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.libraryService.softDelete(user, id);
  }
}

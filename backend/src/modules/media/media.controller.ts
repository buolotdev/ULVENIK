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
  Req,
  Res,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { SkipThrottle, Throttle } from '@nestjs/throttler';
import { FastifyReply, FastifyRequest } from 'fastify';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import { Public } from '../../common/auth/public.decorator';
import {
  AttachMediaLinkDto,
  CompleteMediaUploadDto,
  CreateMediaCollectionDto,
  InitiateMediaUploadDto,
  ListMediaQueryDto,
  UpdateMediaCollectionDto,
  UpdateMediaDto,
} from './dto/media.dto';
import { MediaService } from './media.service';

@ApiTags('Private Media Storage')
@ApiBearerAuth('access-token')
@Controller('media')
export class MediaController {
  constructor(private readonly mediaService: MediaService) {}

  @Post('uploads/initiate')
  @Throttle({ default: { limit: 30, ttl: 60000 } })
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({
    summary:
      'Initiate a private single-PUT or resumable S3 multipart upload with opaque UUID storage key',
  })
  initiateUpload(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: InitiateMediaUploadDto,
  ) {
    return this.mediaService.initiateUpload(user, dto);
  }

  @Post(':id/complete')
  @HttpCode(HttpStatus.ACCEPTED)
  @ApiOperation({
    summary:
      'Finalize upload, verify magic bytes/integrity, and enqueue async thumbnail & optimization worker (202 Accepted)',
  })
  completeUpload(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CompleteMediaUploadDto,
  ) {
    return this.mediaService.completeUpload(user, id, dto);
  }

  @Get()
  @Throttle({ default: { limit: 300, ttl: 60000 } })
  @ApiOperation({ summary: 'List media metadata with pagination and filters' })
  list(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: ListMediaQueryDto,
    @Req() req: FastifyRequest,
  ) {
    return this.mediaService.list(user, query, this.extractApiBaseUrl(req));
  }

  @Get('storage')
  @ApiOperation({ summary: 'Summarize private media storage usage by file type' })
  getStorageUsage(@CurrentUser() user: AuthenticatedUser) {
    return this.mediaService.getStorageUsage(user);
  }

  @Get('collections')
  @ApiOperation({ summary: 'List custom media collections' })
  listCollections(
    @CurrentUser() user: AuthenticatedUser,
    @Query('dogId') dogId?: string,
  ) {
    return this.mediaService.listCollections(user, dogId);
  }

  @Post('collections')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Create a custom media collection' })
  createCollection(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateMediaCollectionDto,
  ) {
    return this.mediaService.createCollection(user, dto);
  }

  @Patch('collections/:id')
  @ApiOperation({ summary: 'Rename a media collection' })
  updateCollection(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateMediaCollectionDto,
  ) {
    return this.mediaService.updateCollection(user, id, dto);
  }

  @Delete('collections/:id')
  @ApiOperation({ summary: 'Soft-delete a media collection (files remain in library)' })
  deleteCollection(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.mediaService.deleteCollection(user, id);
  }

  @Put(':id/content')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({
    summary: 'Upload raw media binary directly through API into private S3 storage',
  })
  uploadContent(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Req() req: FastifyRequest,
  ) {
    const raw = req.body;
    const buffer = Buffer.isBuffer(raw) ? raw : Buffer.alloc(0);
    return this.mediaService.uploadContent(
      user,
      id,
      buffer,
      this.extractApiBaseUrl(req),
    );
  }

  @Public()
  @SkipThrottle()
  @Get(':id/content')
  @ApiOperation({
    summary:
      'Stream signed media content (original or thumbnail) with HTTP Range 206 support',
  })
  async getContent(
    @Param('id', ParseUUIDPipe) id: string,
    @Query('exp') exp: string | undefined,
    @Query('sig') sig: string | undefined,
    @Query('variant') variant: string | undefined,
    @Req() req: FastifyRequest,
    @Res() reply: FastifyReply,
  ) {
    const file = await this.mediaService.verifyAndGetContent(
      id,
      exp,
      sig,
      variant,
      typeof req.headers.range === 'string' ? req.headers.range : undefined,
    );

    if (file.statusCode === 416) {
      return reply
        .code(416)
        .header('Content-Range', `bytes */${file.totalSize ?? 0}`)
        .send();
    }

    reply
      .code(file.statusCode)
      .header('Content-Type', file.mimeType)
      .header('Accept-Ranges', 'bytes')
      .header('Cache-Control', 'private, max-age=300')
      .header('Cross-Origin-Resource-Policy', 'cross-origin');

    if (file.contentLength !== undefined) {
      reply.header('Content-Length', String(file.contentLength));
    }
    if (file.contentRange) {
      reply.header('Content-Range', file.contentRange);
    }

    return reply.send(file.stream ?? file.buffer);
  }

  @Get(':id')
  @Throttle({ default: { limit: 300, ttl: 60000 } })
  @ApiOperation({
    summary: 'Get media metadata + short-lived private pre-signed view/streaming URL',
  })
  getById(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Req() req: FastifyRequest,
  ) {
    return this.mediaService.getById(user, id, this.extractApiBaseUrl(req));
  }

  private extractApiBaseUrl(req: FastifyRequest): string {
    const forwardedProto = req.headers['x-forwarded-proto'];
    const proto =
      (Array.isArray(forwardedProto) ? forwardedProto[0] : forwardedProto) ||
      req.protocol ||
      'http';
    const host = req.headers.host || 'localhost:3000';
    return `${proto}://${host}/api/v1`;
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update media title, description, mediaDate, or favourite flag' })
  update(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateMediaDto,
  ) {
    return this.mediaService.update(user, id, dto);
  }

  @Post(':id/links')
  @HttpCode(HttpStatus.CREATED)
  @ApiOperation({ summary: 'Attach a media item to a session, health record, competition, milestone, or collection' })
  attachLink(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: AttachMediaLinkDto,
  ) {
    return this.mediaService.attachLink(user, id, dto);
  }

  @Delete(':id/links/:linkId')
  @ApiOperation({ summary: 'Unlink a media item from a record (file stays in library)' })
  detachLink(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('linkId', ParseUUIDPipe) linkId: string,
  ) {
    return this.mediaService.detachLink(user, id, linkId);
  }

  @Delete(':id')
  @ApiOperation({
    summary: 'Soft-delete media and schedule cloud purge after 30-day retention grace window',
  })
  softDelete(
    @CurrentUser() user: AuthenticatedUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.mediaService.softDelete(user, id);
  }
}

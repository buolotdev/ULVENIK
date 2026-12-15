import { Controller, Get, Injectable, Module, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { AccountRole, EntitlementTier } from '@prisma/client';
import { IsOptional, IsString, IsUUID, MaxLength, MinLength } from 'class-validator';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import {
  buildPaginatedResult,
  PaginationQueryDto,
} from '../../common/dto/pagination.dto';
import { PrismaService } from '../../database/prisma.service';

export class GlobalSearchQueryDto extends PaginationQueryDto {
  @ApiProperty({ example: 'recall', description: 'Partial, case-insensitive search query' })
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  q!: string;

  @ApiPropertyOptional({ description: 'Optional filter to a single dog UUID' })
  @IsUUID()
  @IsOptional()
  dogId?: string;
}

export interface SearchHit {
  entity_type: string;
  id: string;
  title: string;
  subtitle: string;
  dog_id?: string | null;
  updated_at: string;
}

@Injectable()
export class SearchService {
  constructor(private readonly prisma: PrismaService) {}

  async search(user: AuthenticatedUser, query: GlobalSearchQueryDto) {
    const term = query.q.trim();
    const dogFilter = query.dogId ? { dogId: query.dogId } : {};
    const takePerBucket = Math.min(query.limit, 25);

    const hasTrainer =
      user.role === AccountRole.ADMIN ||
      user.entitlements.includes(EntitlementTier.TRAINER_PACK);
    const hasSport =
      user.role === AccountRole.ADMIN ||
      user.entitlements.includes(EntitlementTier.SPORT_PACK);

    const [
      dogs,
      sessions,
      skills,
      scActivities,
      goals,
      healthRecords,
      milestones,
      libraryItems,
      sports,
      competitions,
      trainerClients,
    ] = await Promise.all([
      this.prisma.dog.findMany({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          ...(query.dogId ? { id: query.dogId } : {}),
          OR: [
            { name: { contains: term, mode: 'insensitive' } },
            { breed: { contains: term, mode: 'insensitive' } },
          ],
        },
        take: takePerBucket,
      }),
      this.prisma.session.findMany({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          ...dogFilter,
          OR: [
            { name: { contains: term, mode: 'insensitive' } },
            { notes: { contains: term, mode: 'insensitive' } },
            { location: { contains: term, mode: 'insensitive' } },
          ],
        },
        take: takePerBucket,
      }),
      this.prisma.skillExercise.findMany({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          ...dogFilter,
          OR: [
            { name: { contains: term, mode: 'insensitive' } },
            { description: { contains: term, mode: 'insensitive' } },
          ],
        },
        take: takePerBucket,
      }),
      this.prisma.scActivity.findMany({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          ...dogFilter,
          name: { contains: term, mode: 'insensitive' },
        },
        take: takePerBucket,
      }),
      this.prisma.goal.findMany({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          ...dogFilter,
          OR: [
            { title: { contains: term, mode: 'insensitive' } },
            { description: { contains: term, mode: 'insensitive' } },
          ],
        },
        take: takePerBucket,
      }),
      this.prisma.healthRecord.findMany({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          ...dogFilter,
          OR: [
            { title: { contains: term, mode: 'insensitive' } },
            { area: { contains: term, mode: 'insensitive' } },
            { notes: { contains: term, mode: 'insensitive' } },
          ],
        },
        take: takePerBucket,
      }),
      this.prisma.milestone.findMany({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          ...dogFilter,
          title: { contains: term, mode: 'insensitive' },
        },
        take: takePerBucket,
      }),
      this.prisma.libraryItem.findMany({
        where: {
          ownerUserId: user.userId,
          isDeleted: false,
          name: { contains: term, mode: 'insensitive' },
        },
        take: takePerBucket,
      }),
      hasSport
        ? this.prisma.sport.findMany({
            where: {
              ownerUserId: user.userId,
              isDeleted: false,
              name: { contains: term, mode: 'insensitive' },
            },
            take: takePerBucket,
          })
        : Promise.resolve([]),
      hasSport
        ? this.prisma.competition.findMany({
            where: {
              ownerUserId: user.userId,
              isDeleted: false,
              ...dogFilter,
              OR: [
                { name: { contains: term, mode: 'insensitive' } },
                { location: { contains: term, mode: 'insensitive' } },
              ],
            },
            take: takePerBucket,
          })
        : Promise.resolve([]),
      hasTrainer
        ? this.prisma.trainerClient.findMany({
            where: {
              ownerUserId: user.userId,
              isDeleted: false,
              OR: [
                { name: { contains: term, mode: 'insensitive' } },
                { email: { contains: term, mode: 'insensitive' } },
              ],
            },
            take: takePerBucket,
          })
        : Promise.resolve([]),
    ]);

    const hits: SearchHit[] = [
      ...dogs.map((d) => ({
        entity_type: 'dog',
        id: d.id,
        title: d.name,
        subtitle: d.breed,
        dog_id: d.id,
        updated_at: d.updatedAt.toISOString(),
      })),
      ...sessions.map((s) => ({
        entity_type: 'session',
        id: s.id,
        title: s.name,
        subtitle: s.sessionType,
        dog_id: s.dogId,
        updated_at: s.updatedAt.toISOString(),
      })),
      ...skills.map((k) => ({
        entity_type: 'skill_exercise',
        id: k.id,
        title: k.name,
        subtitle: k.kind,
        dog_id: k.dogId,
        updated_at: k.updatedAt.toISOString(),
      })),
      ...scActivities.map((a) => ({
        entity_type: 'sc_activity',
        id: a.id,
        title: a.name,
        subtitle: 'S&C Activity',
        dog_id: a.dogId,
        updated_at: a.updatedAt.toISOString(),
      })),
      ...goals.map((g) => ({
        entity_type: 'goal',
        id: g.id,
        title: g.title,
        subtitle: `${g.category} · ${g.status}`,
        dog_id: g.dogId,
        updated_at: g.updatedAt.toISOString(),
      })),
      ...healthRecords.map((h) => ({
        entity_type: 'health_record',
        id: h.id,
        title: h.title || h.category,
        subtitle: h.category,
        dog_id: h.dogId,
        updated_at: h.updatedAt.toISOString(),
      })),
      ...milestones.map((m) => ({
        entity_type: 'milestone',
        id: m.id,
        title: m.title,
        subtitle: 'Milestone',
        dog_id: m.dogId,
        updated_at: m.updatedAt.toISOString(),
      })),
      ...libraryItems.map((l) => ({
        entity_type: 'library_item',
        id: l.id,
        title: l.name,
        subtitle: l.kind,
        updated_at: l.updatedAt.toISOString(),
      })),
      ...sports.map((sp) => ({
        entity_type: 'sport',
        id: sp.id,
        title: sp.name,
        subtitle: 'Sport',
        updated_at: sp.updatedAt.toISOString(),
      })),
      ...competitions.map((c) => ({
        entity_type: 'competition',
        id: c.id,
        title: c.name,
        subtitle: c.status,
        dog_id: c.dogId,
        updated_at: c.updatedAt.toISOString(),
      })),
      ...trainerClients.map((tc) => ({
        entity_type: 'trainer_client',
        id: tc.id,
        title: tc.name,
        subtitle: tc.email || 'Trainer Client',
        updated_at: tc.updatedAt.toISOString(),
      })),
    ];

    hits.sort(
      (a, b) =>
        new Date(b.updated_at).getTime() - new Date(a.updated_at).getTime(),
    );

    const start = (query.page - 1) * query.limit;
    const paged = hits.slice(start, start + query.limit);
    return buildPaginatedResult(paged, hits.length, query.page, query.limit);
  }
}

@ApiTags('Global Search')
@ApiBearerAuth('access-token')
@Controller('search')
export class SearchController {
  constructor(private readonly searchService: SearchService) {}

  @Get()
  @ApiOperation({
    summary:
      'Instant global search across all user-permitted Core, Trainer Pack, and Sport Pack entities',
  })
  search(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: GlobalSearchQueryDto,
  ) {
    return this.searchService.search(user, query);
  }
}

@Module({
  controllers: [SearchController],
  providers: [SearchService],
  exports: [SearchService],
})
export class SearchModule {}

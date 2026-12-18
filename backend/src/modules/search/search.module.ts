import { Controller, Get, Injectable, Module, Query } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { AccountRole, EntitlementTier, Prisma } from '@prisma/client';
import { IsOptional, IsString, IsUUID, MaxLength, MinLength } from 'class-validator';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { CurrentUser } from '../../common/auth/current-user.decorator';
import {
  buildPaginatedResult,
  PaginationQueryDto,
} from '../../common/dto/pagination.dto';
import { PrismaService } from '../../database/prisma.service';

export class GlobalSearchQueryDto extends PaginationQueryDto {
  @ApiProperty({ example: 'recall', description: 'Partial or typo-tolerant search query' })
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
  relevance?: number;
}

interface TrgmRow {
  entity_type: string;
  id: string;
  title: string | null;
  subtitle: string | null;
  dog_id: string | null;
  updated_at: Date;
  score: number;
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
      trgmHits,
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
      this.queryTrigramHits(user.userId, term, query.dogId, hasTrainer),
    ]);

    const exactHits: SearchHit[] = [
      ...dogs.map((d) => ({
        entity_type: 'dog',
        id: d.id,
        title: d.name,
        subtitle: d.breed,
        dog_id: d.id,
        updated_at: d.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...sessions.map((s) => ({
        entity_type: 'session',
        id: s.id,
        title: s.name,
        subtitle: s.sessionType,
        dog_id: s.dogId,
        updated_at: s.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...skills.map((k) => ({
        entity_type: 'skill_exercise',
        id: k.id,
        title: k.name,
        subtitle: k.kind,
        dog_id: k.dogId,
        updated_at: k.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...scActivities.map((a) => ({
        entity_type: 'sc_activity',
        id: a.id,
        title: a.name,
        subtitle: 'S&C Activity',
        dog_id: a.dogId,
        updated_at: a.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...goals.map((g) => ({
        entity_type: 'goal',
        id: g.id,
        title: g.title,
        subtitle: `${g.category} · ${g.status}`,
        dog_id: g.dogId,
        updated_at: g.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...healthRecords.map((h) => ({
        entity_type: 'health_record',
        id: h.id,
        title: h.title || h.category,
        subtitle: h.category,
        dog_id: h.dogId,
        updated_at: h.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...milestones.map((m) => ({
        entity_type: 'milestone',
        id: m.id,
        title: m.title,
        subtitle: 'Milestone',
        dog_id: m.dogId,
        updated_at: m.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...libraryItems.map((l) => ({
        entity_type: 'library_item',
        id: l.id,
        title: l.name,
        subtitle: l.kind,
        updated_at: l.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...sports.map((sp) => ({
        entity_type: 'sport',
        id: sp.id,
        title: sp.name,
        subtitle: 'Sport',
        updated_at: sp.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...competitions.map((c) => ({
        entity_type: 'competition',
        id: c.id,
        title: c.name,
        subtitle: c.status,
        dog_id: c.dogId,
        updated_at: c.updatedAt.toISOString(),
        relevance: 1.0,
      })),
      ...trainerClients.map((tc) => ({
        entity_type: 'trainer_client',
        id: tc.id,
        title: tc.name,
        subtitle: tc.email || 'Trainer Client',
        updated_at: tc.updatedAt.toISOString(),
        relevance: 1.0,
      })),
    ];

    const deduped = new Map<string, SearchHit>();
    for (const hit of exactHits) {
      deduped.set(`${hit.entity_type}:${hit.id}`, hit);
    }
    for (const fuzzy of trgmHits) {
      const key = `${fuzzy.entity_type}:${fuzzy.id}`;
      if (!deduped.has(key)) {
        deduped.set(key, {
          entity_type: fuzzy.entity_type,
          id: fuzzy.id,
          title: fuzzy.title || fuzzy.entity_type,
          subtitle: fuzzy.subtitle || fuzzy.entity_type,
          dog_id: fuzzy.dog_id,
          updated_at:
            fuzzy.updated_at instanceof Date
              ? fuzzy.updated_at.toISOString()
              : String(fuzzy.updated_at),
          relevance: Number(fuzzy.score.toFixed(3)),
        });
      }
    }

    const hits = Array.from(deduped.values()).sort((a, b) => {
      const scoreDiff = (b.relevance ?? 0) - (a.relevance ?? 0);
      if (Math.abs(scoreDiff) > 0.05) return scoreDiff;
      return new Date(b.updated_at).getTime() - new Date(a.updated_at).getTime();
    });

    const start = (query.page - 1) * query.limit;
    const paged = hits.slice(start, start + query.limit);
    return buildPaginatedResult(paged, hits.length, query.page, query.limit);
  }

  async suggestions(user: AuthenticatedUser, query: GlobalSearchQueryDto) {
    const res = await this.search(user, {
      ...query,
      page: 1,
      limit: Math.min(query.limit ?? 10, 15),
    });
    const seen = new Set<string>();
    const items: Array<{ text: string; entity_type: string; id: string }> = [];
    for (const hit of res.items) {
      const normalized = hit.title.trim().toLowerCase();
      if (!normalized || seen.has(normalized)) continue;
      seen.add(normalized);
      items.push({
        text: hit.title,
        entity_type: hit.entity_type,
        id: hit.id,
      });
    }
    return { query: query.q.trim(), suggestions: items };
  }

  /**
   * Executes PostgreSQL pg_trgm typo-tolerant similarity search safely.
   * Gracefully falls back to empty array in non-PostgreSQL or unit-test mock runtimes.
   */
  private async queryTrigramHits(
    userId: string,
    term: string,
    dogId: string | undefined,
    includeTrainer: boolean,
  ): Promise<TrgmRow[]> {
    if (
      term.length < 3 ||
      typeof this.prisma.$queryRaw !== 'function'
    ) {
      return [];
    }

    const dogFilterSql = dogId ? Prisma.sql`AND dog_id = ${dogId}::uuid` : Prisma.empty;
    const dogIdFilterSql = dogId ? Prisma.sql`AND id = ${dogId}::uuid` : Prisma.empty;
    const trainerUnion = includeTrainer
      ? Prisma.sql`
        UNION ALL
        SELECT 'trainer_client' AS entity_type, id::text, name AS title, COALESCE(NULLIF(email, ''), 'Trainer Client') AS subtitle, NULL::text AS dog_id, updated_at,
               similarity(name, ${term}) AS score
        FROM trainer_clients
        WHERE owner_user_id = ${userId}::uuid AND is_deleted = false AND similarity(name, ${term}) > 0.25
      `
      : Prisma.empty;

    try {
      return await this.prisma.$queryRaw<TrgmRow[]>(Prisma.sql`
        SELECT * FROM (
          SELECT 'dog' AS entity_type, id::text, name AS title, breed AS subtitle, id::text AS dog_id, updated_at,
                 GREATEST(similarity(name, ${term}), similarity(breed, ${term})) AS score
          FROM dogs
          WHERE owner_user_id = ${userId}::uuid AND is_deleted = false ${dogIdFilterSql}
            AND GREATEST(similarity(name, ${term}), similarity(breed, ${term})) > 0.25

          UNION ALL
          SELECT 'session' AS entity_type, id::text, name AS title, session_type::text AS subtitle, dog_id::text AS dog_id, updated_at,
                 GREATEST(similarity(name, ${term}), similarity(notes, ${term})) AS score
          FROM sessions
          WHERE owner_user_id = ${userId}::uuid AND is_deleted = false ${dogFilterSql}
            AND GREATEST(similarity(name, ${term}), similarity(notes, ${term})) > 0.25

          UNION ALL
          SELECT 'skill_exercise' AS entity_type, id::text, name AS title, kind::text AS subtitle, dog_id::text AS dog_id, updated_at,
                 similarity(name, ${term}) AS score
          FROM skills_exercises
          WHERE owner_user_id = ${userId}::uuid AND is_deleted = false ${dogFilterSql}
            AND similarity(name, ${term}) > 0.25

          UNION ALL
          SELECT 'sc_activity' AS entity_type, id::text, name AS title, 'S&C Activity' AS subtitle, dog_id::text AS dog_id, updated_at,
                 similarity(name, ${term}) AS score
          FROM sc_activities
          WHERE owner_user_id = ${userId}::uuid AND is_deleted = false ${dogFilterSql}
            AND similarity(name, ${term}) > 0.25

          UNION ALL
          SELECT 'goal' AS entity_type, id::text, title, (category || ' · ' || status::text) AS subtitle, dog_id::text AS dog_id, updated_at,
                 similarity(title, ${term}) AS score
          FROM goals
          WHERE owner_user_id = ${userId}::uuid AND is_deleted = false ${dogFilterSql}
            AND similarity(title, ${term}) > 0.25

          UNION ALL
          SELECT 'health_record' AS entity_type, id::text, COALESCE(NULLIF(title, ''), category::text) AS title, category::text AS subtitle, dog_id::text AS dog_id, updated_at,
                 GREATEST(similarity(title, ${term}), similarity(notes, ${term})) AS score
          FROM health_records
          WHERE owner_user_id = ${userId}::uuid AND is_deleted = false ${dogFilterSql}
            AND GREATEST(similarity(title, ${term}), similarity(notes, ${term})) > 0.25
          ${trainerUnion}
        ) matches
        ORDER BY score DESC, updated_at DESC
        LIMIT 30
      `);
    } catch {
      return [];
    }
  }
}

@ApiTags('Global Search')
@ApiBearerAuth('access-token')
@Controller('search')
export class SearchController {
  constructor(private readonly searchService: SearchService) {}

  @Get('suggestions')
  @ApiOperation({ summary: 'Autocomplete suggestions across user entities' })
  suggestions(
    @CurrentUser() user: AuthenticatedUser,
    @Query() query: GlobalSearchQueryDto,
  ) {
    return this.searchService.suggestions(user, query);
  }

  @Get()
  @ApiOperation({
    summary:
      'Instant typo-tolerant global search across all user-permitted Core, Trainer Pack, and Sport Pack entities',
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

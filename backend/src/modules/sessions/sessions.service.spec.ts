import { NotFoundException } from '@nestjs/common';
import { AccountRole, EntitlementTier, SessionType } from '@prisma/client';
import { AuthenticatedUser } from '../../common/auth/auth.types';
import { PrismaService } from '../../database/prisma.service';
import { SessionsService } from './sessions.service';

describe('SessionsService (Milestone 2)', () => {
  const user: AuthenticatedUser = {
    userId: 'aaaa1111-1111-4111-8111-111111111111',
    email: 'handler@ulvenik.com',
    role: AccountRole.USER,
    deviceId: 'dddd1111-1111-4111-8111-111111111111',
    entitlements: [EntitlementTier.CORE],
  };

  it('rejects session creation when referenced dog does not belong to user', async () => {
    const prismaMock = {
      dog: { findFirst: jest.fn().mockResolvedValue(null) },
    } as unknown as PrismaService;

    const service = new SessionsService(prismaMock);
    await expect(
      service.create(user, {
        dogId: '99999999-9999-4999-8999-999999999999',
        sessionType: SessionType.TRAINING,
        name: 'Park Recall',
        sessionDate: new Date().toISOString(),
      }),
    ).rejects.toThrow(NotFoundException);
  });

  it('creates session with normalized join records and projects onto timeline', async () => {
    const dogId = '22222222-2222-4222-8222-222222222222';
    const sessionId = '33333333-3333-4333-8333-333333333333';
    const timelineUpsert = jest.fn().mockResolvedValue({});
    const dogUpdate = jest.fn().mockResolvedValue({});

    const prismaMock = {
      dog: {
        findFirst: jest.fn().mockResolvedValue({ id: dogId, ownerUserId: user.userId }),
        update: dogUpdate,
      },
      session: {
        create: jest.fn(({ data }) =>
          Promise.resolve({
            ...data,
            id: data.id ?? sessionId,
            recordVersion: 1,
          }),
        ),
      },
      timelineEvent: {
        upsert: timelineUpsert,
      },
    } as unknown as PrismaService;

    const service = new SessionsService(prismaMock);
    const created = await service.create(user, {
      dogId,
      sessionType: SessionType.SC,
      name: 'Cavaletti & Balance',
      sessionDate: '2026-12-01T09:00:00.000Z',
      durationMinutes: 20,
      tags: ['Indoor', ' indoor ', 'Balance'],
    });

    expect(created.id).toBe(sessionId);
    expect(timelineUpsert).toHaveBeenCalledTimes(1);
    expect(timelineUpsert.mock.calls[0][0].create.category).toBe('S&C');
    expect(dogUpdate).toHaveBeenCalledTimes(1);
  });
});

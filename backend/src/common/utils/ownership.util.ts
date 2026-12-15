import { ConflictException, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';

/**
 * Enforces optimistic locking when client provides expectedRecordVersion (Backend Part 1 & Part 3).
 */
export function assertOptimisticVersion(
  currentVersion: number,
  expectedVersion?: number,
): void {
  if (expectedVersion !== undefined && currentVersion !== expectedVersion) {
    throw new ConflictException({
      error_code: 'VERSION_CONFLICT',
      message: `Record has been modified on another device (expected version ${expectedVersion}, current version ${currentVersion}).`,
    });
  }
}

/**
 * Verifies a referenced dog exists, is not soft-deleted, and belongs to ownerUserId.
 */
export async function assertDogOwned(
  prisma: PrismaService,
  dogId: string,
  ownerUserId: string,
) {
  const dog = await prisma.dog.findFirst({
    where: { id: dogId, ownerUserId, isDeleted: false },
  });
  if (!dog) {
    throw new NotFoundException({
      error_code: 'DOG_NOT_FOUND',
      message: 'Referenced dog profile was not found for this account.',
    });
  }
  return dog;
}

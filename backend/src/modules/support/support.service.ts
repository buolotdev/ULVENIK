import { Injectable } from '@nestjs/common';
import { randomInt } from 'crypto';
import { AuditService } from '../../common/audit/audit.service';
import { MailerService } from '../../common/mailer/mailer.service';
import { CreateSupportTicketDto } from './dto/create-support-ticket.dto';

@Injectable()
export class SupportService {
  constructor(
    private readonly auditService: AuditService,
    private readonly mailerService: MailerService,
  ) {}

  async submitTicket(dto: CreateSupportTicketDto, ipAddress?: string) {
    const ticketId = `ULV-${randomInt(10000, 99999)}`;
    const submittedAt = new Date().toISOString();

    await this.auditService.record({
      action: 'support_ticket_submitted',
      resourceType: 'support_ticket',
      resourceId: ticketId,
      ipAddress,
      metadata: {
        type: dto.type,
        category: dto.category ?? null,
        subject: dto.subject.trim(),
        replyEmail: dto.replyEmail?.trim() ?? null,
        attachmentCount: dto.attachments?.length ?? 0,
      },
    });

    await this.mailerService.sendSupportTicket({
      ticketId,
      type: dto.type,
      category: dto.category?.trim(),
      subject: dto.subject.trim(),
      message: dto.message.trim(),
      steps: dto.steps?.trim(),
      replyEmail: dto.replyEmail?.trim(),
      attachments: dto.attachments,
    });

    return {
      ticketId,
      status: 'received',
      submittedAt,
    };
  }
}

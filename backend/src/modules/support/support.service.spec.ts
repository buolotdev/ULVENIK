import { SupportService } from './support.service';
import { AuditService } from '../../common/audit/audit.service';
import { MailerService } from '../../common/mailer/mailer.service';

describe('SupportService', () => {
  it('generates a ULV ticket ID, records an audit log, and dispatches mailer notification', async () => {
    const auditMock = { record: jest.fn().mockResolvedValue(undefined) } as unknown as AuditService;
    const mailerMock = { sendSupportTicket: jest.fn().mockResolvedValue(undefined) } as unknown as MailerService;

    const service = new SupportService(auditMock, mailerMock);
    const result = await service.submitTicket(
      {
        type: 'contact',
        category: 'Account',
        subject: 'Unable to update email',
        message: 'Testing support submission',
        replyEmail: 'handler@ulvenik.com',
        attachments: ['screenshot.png'],
      },
      '127.0.0.1',
    );

    expect(result.ticketId).toMatch(/^ULV-\d{5}$/);
    expect(result.status).toBe('received');
    expect(auditMock.record).toHaveBeenCalledWith(
      expect.objectContaining({
        action: 'support_ticket_submitted',
        resourceType: 'support_ticket',
        resourceId: result.ticketId,
      }),
    );
    expect(mailerMock.sendSupportTicket).toHaveBeenCalledWith(
      expect.objectContaining({
        ticketId: result.ticketId,
        type: 'contact',
        subject: 'Unable to update email',
      }),
    );
  });
});

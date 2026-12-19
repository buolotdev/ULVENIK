import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as nodemailer from 'nodemailer';

@Injectable()
export class MailerService {
  private readonly logger = new Logger(MailerService.name);
  private readonly transporter: nodemailer.Transporter;
  private readonly fromAddress: string;

  constructor(private readonly config: ConfigService) {
    this.fromAddress = this.config.get<string>(
      'SMTP_FROM',
      'no-reply@ulvenik.local',
    );
    const user = this.config.get<string>('SMTP_USER', '');
    const pass = this.config.get<string>('SMTP_PASSWORD', '');

    this.transporter = nodemailer.createTransport({
      host: this.config.get<string>('SMTP_HOST', 'localhost'),
      port: this.config.get<number>('SMTP_PORT', 1025),
      secure: this.config.get<string>('SMTP_SECURE', 'false') === 'true',
      auth: user && pass ? { user, pass } : undefined,
      connectionTimeout: 8000,
      greetingTimeout: 8000,
      socketTimeout: 10000,
    });
  }

  async sendEmailVerification(email: string, rawToken: string): Promise<void> {
    const base = this.config
      .get<string>('PUBLIC_API_URL', 'https://ulvenik-api.onrender.com')
      .replace(/\/+$/, '');
    const prefix = this.config.get<string>('API_PREFIX', 'api/v1');
    const link = `${base}/${prefix}/auth/verify-email?token=${encodeURIComponent(rawToken)}`;
    await this.sendSafe({
      to: email,
      subject: 'Verify your ULVENIK account email',
      text: `Welcome to ULVENIK. Verify your email within 24 hours by opening this link: ${link}`,
      html:
        `<p>Welcome to <strong>ULVENIK</strong>.</p>` +
        `<p>Tap the button below to verify your email (valid for 24 hours):</p>` +
        `<p><a href="${link}" style="display:inline-block;padding:12px 24px;background:#2F7D4F;color:#ffffff;text-decoration:none;border-radius:8px;font-weight:600">Verify my email</a></p>` +
        `<p style="color:#666;font-size:12px">If the button does not work, copy this link into your browser:<br>${link}</p>`,
    });
  }

  async sendEmailChangeVerification(
    newEmail: string,
    rawToken: string,
  ): Promise<void> {
    await this.sendSafe({
      to: newEmail,
      subject: 'Confirm your new ULVENIK email address',
      text: `Confirm changing your ULVENIK email address by entering this token within 1 hour: ${rawToken}. If you did not request this, secure your account immediately.`,
      html: `<p>Confirm your new <strong>ULVENIK</strong> email address using this token (expires in 1 hour): <code>${rawToken}</code></p>`,
    });
  }

  async sendPasswordReset(email: string, rawToken: string): Promise<void> {
    await this.sendSafe({
      to: email,
      subject: 'Reset your ULVENIK password',
      text: `You requested a password reset. Use this token within 1 hour: ${rawToken}. If you did not request this, you can safely ignore this email.`,
      html: `<p>You requested a password reset for your <strong>ULVENIK</strong> account.</p><p>Reset token (expires in 1 hour): <code>${rawToken}</code></p>`,
    });
  }

  async sendAccountDeletionScheduled(
    email: string,
    purgeScheduledAt: Date,
    retentionDays: number,
  ): Promise<void> {
    const formattedDate = purgeScheduledAt.toISOString().slice(0, 10);
    await this.sendSafe({
      to: email,
      subject: 'Your ULVENIK account deletion is scheduled',
      text:
        `We received your request to delete your ULVENIK account. ` +
        `Your account and all connected devices have been deactivated. ` +
        `Permanent deletion is scheduled for ${formattedDate} (${retentionDays}-day grace period). ` +
        `If you did not request this, contact support immediately.`,
      html:
        `<p>We received your request to delete your <strong>ULVENIK</strong> account.</p>` +
        `<p>Your account has been deactivated and all signed-in devices have been revoked. ` +
        `Permanent deletion is scheduled for <strong>${formattedDate}</strong> ` +
        `(${retentionDays}-day grace period).</p>` +
        `<p style="color:#666;font-size:12px">If you did not request this, please contact support immediately.</p>`,
    });
  }

  async sendSupportTicket(params: {
    ticketId: string;
    type: string;
    category?: string;
    subject: string;
    message: string;
    steps?: string;
    replyEmail?: string;
    attachments?: string[];
  }): Promise<void> {
    const to = this.config.get<string>('SUPPORT_EMAIL', 'support@ulvenik.local');
    const esc = (v: string) =>
      v
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;');

    const lines = [
      `Ticket: ${params.ticketId}`,
      `Type: ${params.type}`,
      ifLine('Category', params.category),
      ifLine('Reply Email', params.replyEmail),
      `Subject: ${params.subject}`,
      '',
      'Message:',
      params.message,
      ...(params.steps ? ['', 'Steps to reproduce:', params.steps] : []),
      ...(params.attachments && params.attachments.length > 0
        ? ['', `Attachments: ${params.attachments.join(', ')}`]
        : []),
    ].filter((line): line is string => line !== null);

    await this.sendSafe({
      to,
      subject: `[ULVENIK ${params.ticketId}] (${params.type}) ${params.subject}`,
      text: lines.join('\n'),
      html: `<pre style="font-family:sans-serif;white-space:pre-wrap;">${esc(lines.join('\n'))}</pre>`,
    });

    function ifLine(label: string, value?: string): string | null {
      return value && value.trim().length > 0 ? `${label}: ${value.trim()}` : null;
    }
  }

  private async sendSafe(options: {
    to: string;
    subject: string;
    text: string;
    html: string;
  }): Promise<void> {
    const resendKey =
      this.config.get<string>('RESEND_API_KEY', '').trim() ||
      (this.config.get<string>('SMTP_PASSWORD', '').trim().startsWith('re_')
        ? this.config.get<string>('SMTP_PASSWORD', '').trim()
        : '');

    if (resendKey) {
      try {
        const res = await fetch('https://api.resend.com/emails', {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${resendKey}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            from: this.fromAddress,
            to: [options.to],
            subject: options.subject,
            text: options.text,
            html: options.html,
          }),
          signal: AbortSignal.timeout(10000),
        });
        if (!res.ok) {
          const detail = await res.text().catch(() => '');
          this.logger.warn(
            `Resend API delivery failed (${res.status}) for "${options.subject}": ${detail}`,
          );
        }
      } catch (error) {
        this.logger.warn(
          `Resend API delivery error (${options.subject}): ${error instanceof Error ? error.message : 'unknown'}`,
        );
      }
      return;
    }

    try {
      await this.transporter.sendMail({
        from: this.fromAddress,
        ...options,
      });
    } catch (error) {
      this.logger.warn(
        `Transactional email delivery skipped/failed (${options.subject}): ${error instanceof Error ? error.message : 'unknown'}`,
      );
    }
  }
}

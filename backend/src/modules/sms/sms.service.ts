import { Inject, Injectable, Logger } from '@nestjs/common';
import { ENV, type Env } from '../../config/env';
import { maskPhone } from '../../common/phone';

export type SmsTemplate = 'otp' | 'guardian_consent';

export interface SmsMessage {
  /** 10-digit Indian mobile. */
  to: string;
  template: SmsTemplate;
  vars: Record<string, string>;
}

/**
 * Sends transactional SMS. Indian telecom rules (TRAI DLT) only allow
 * pre-registered templates, so callers pick a template and fill its
 * variables; they never send free text.
 */
export abstract class SmsSender {
  abstract send(msg: SmsMessage): Promise<void>;
}

/** Development: writes the message to the server log instead of sending it. */
export class ConsoleSmsSender extends SmsSender {
  private readonly log = new Logger('SMS');
  readonly sent: SmsMessage[] = [];

  send(msg: SmsMessage) {
    this.sent.push(msg);
    this.log.log(
      `[not sent] ${msg.template} to ${maskPhone(msg.to)}: ${JSON.stringify(msg.vars)}`,
    );
    return Promise.resolve();
  }
}

/**
 * MSG91 Flow API with DLT-approved templates. Needs MSG91_AUTH_KEY and one
 * template ID per message type, set up in the MSG91 dashboard once DLT
 * registration is approved.
 */
@Injectable()
export class Msg91SmsSender extends SmsSender {
  private readonly log = new Logger('SMS');

  constructor(@Inject(ENV) private readonly env: Env) {
    super();
  }

  async send(msg: SmsMessage) {
    if (
      this.env.smsAllowList.length &&
      !this.env.smsAllowList.includes(msg.to)
    ) {
      this.log.warn(
        `Skipped ${msg.template} to ${maskPhone(msg.to)}: not on SMS_ALLOW_LIST`,
      );
      return;
    }
    const templateId =
      msg.template === 'otp'
        ? this.env.msg91OtpTemplateId
        : this.env.msg91GuardianTemplateId;
    if (!templateId)
      throw new Error(`No MSG91 template configured for ${msg.template}`);

    const res = await fetch('https://control.msg91.com/api/v5/flow', {
      method: 'POST',
      headers: {
        authkey: this.env.msg91AuthKey!,
        'content-type': 'application/json',
        accept: 'application/json',
      },
      body: JSON.stringify({
        template_id: templateId,
        short_url: '0',
        recipients: [{ mobiles: `91${msg.to}`, ...msg.vars }],
      }),
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) {
      this.log.error(
        `MSG91 ${res.status} for ${msg.template} to ${maskPhone(msg.to)}`,
      );
      throw new Error('SMS provider error');
    }
  }
}

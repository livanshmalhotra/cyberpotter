/** Same rules as the app's AuthService.normalize, so both sides agree. */
export function normalizeIndianMobile(input: string): string | null {
  let d = input.replace(/[\s\-()]/g, '');
  if (d.startsWith('+91')) d = d.slice(3);
  else if (d.startsWith('91') && d.length === 12) d = d.slice(2);
  else if (d.startsWith('0') && d.length === 11) d = d.slice(1);
  return /^[6-9]\d{9}$/.test(d) ? d : null;
}

export function phoneError(input: string): string {
  const digits = input.replace(/\D/g, '');
  if (!digits) return 'Enter your 10-digit mobile number.';
  if (digits.length < 10)
    return 'That number looks too short. Indian mobile numbers have 10 digits.';
  return "That doesn't look like an Indian mobile number. It should have 10 digits and start with 6, 7, 8 or 9.";
}

/** "+91 98••• ••210". Staff and logs only ever see this form. */
export function maskPhone(phone: string): string {
  return `+91 ${phone.slice(0, 2)}••• ••${phone.slice(7)}`;
}

const NAME_PATTERN = /^\p{L}[\p{L}\p{M} .'-]*$/u;
export const NAME_MAX_LENGTH = 50;

export function cleanName(input: string): string {
  return input.trim().replace(/\s+/g, ' ');
}

/** Same rules and wording as the app's AuthService.validateName. */
export function nameError(input: string): string | null {
  const name = cleanName(input);
  if (!name) return 'Enter your name.';
  if ([...name].length < 2) return 'Enter your name (at least 2 letters).';
  if (name.length > NAME_MAX_LENGTH)
    return `Keep your name under ${NAME_MAX_LENGTH} characters.`;
  if (!NAME_PATTERN.test(name))
    return 'Use letters in your name. Spaces, dots and hyphens are fine.';
  return null;
}

// Values match the Flutter app's enum names (lib/models/enums.dart and
// lib/models/institute.dart), so the app can send and read them unchanged.

export const USER_TYPES = [
  'student',
  'youngAdult',
  'parent',
  'teacher',
  'senior',
  'general',
] as const;
export const AGE_BANDS = [
  'a8to10',
  'a11to13',
  'a14to15',
  'a16to18',
  'a19to25',
  'a26to40',
  'a41to55',
  'a55plus',
] as const;
export const MINOR_AGE_BANDS: readonly string[] = [
  'a8to10',
  'a11to13',
  'a14to15',
  'a16to18',
];
export const NOTIFICATION_FREQUENCIES = [
  'daily',
  'fewDays',
  'weekly',
  'importantOnly',
  'off',
] as const;
export const LANGUAGES = [
  'en',
  'hi',
  'bn',
  'mr',
  'ta',
  'te',
  'kn',
  'gu',
] as const;
export const INSTITUTE_CATEGORIES = [
  'school',
  'college',
  'coaching',
  'work',
] as const;
export const PLATFORMS = ['android', 'ios', 'web'] as const;

export type UserType = (typeof USER_TYPES)[number];
export type AgeBand = (typeof AGE_BANDS)[number];
export type InstituteCategory = (typeof INSTITUTE_CATEGORIES)[number];

// Content (matches lib/models/content.dart and lib/data/topics.dart).
export const CONTENT_TYPES = [
  'alert',
  'tip',
  'short',
  'article',
  'guide',
] as const;
export const CONTENT_TYPE_LABELS: Record<ContentType, string> = {
  alert: 'Scam alert',
  tip: 'Quick tip',
  short: 'Cyber Short',
  article: 'Article',
  guide: 'Action guide',
};
export const SEVERITIES = ['info', 'important', 'urgent'] as const;
export const PUBLISH_STATUSES = [
  'draft',
  'scheduled',
  'published',
  'withdrawn',
] as const;
export const SECTION_TONES = ['normal', 'caution', 'action'] as const;
export const CATEGORIES = [
  { id: 'bullying', name: 'Cyberbullying' },
  { id: 'phishing', name: 'Phishing and fake links' },
  { id: 'banking', name: 'OTP and banking fraud' },
  { id: 'upi', name: 'UPI and payments' },
  { id: 'jobs', name: 'Job and internship scams' },
  { id: 'social', name: 'Social media and privacy' },
  { id: 'accounts', name: 'Passwords and accounts' },
  { id: 'gaming', name: 'Gaming safety' },
  { id: 'ai', name: 'AI and deepfakes' },
  { id: 'strangers', name: 'Online strangers' },
  { id: 'impersonation', name: 'Digital arrest and impersonation' },
  { id: 'parents', name: "Parents' corner" },
] as const;
export const USER_TYPE_LABELS: Record<UserType, string> = {
  student: 'Student',
  youngAdult: 'Young adult',
  parent: 'Parent or guardian',
  teacher: 'Teacher',
  senior: 'Senior citizen',
  general: 'General user',
};
export const AGE_BAND_LABELS: Record<AgeBand, string> = {
  a8to10: '8–10',
  a11to13: '11–13',
  a14to15: '14–15',
  a16to18: '16–18',
  a19to25: '19–25',
  a26to40: '26–40',
  a41to55: '41–55',
  a55plus: '55+',
};

export type ContentType = (typeof CONTENT_TYPES)[number];
export type PublishStatus = (typeof PUBLISH_STATUSES)[number];

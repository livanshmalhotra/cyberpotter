import 'package:flutter/material.dart';

/// A safety category in the Information hub.
class Topic {
  const Topic({required this.id, required this.name, required this.description, required this.icon});

  final String id;
  final String name;
  final String description;
  final IconData icon;
}

const topics = <Topic>[
  Topic(
    id: 'bullying',
    name: 'Cyberbullying',
    description: 'Spot it, stop it, and support someone who is being targeted.',
    icon: Icons.groups_outlined,
  ),
  Topic(
    id: 'phishing',
    name: 'Phishing and fake links',
    description: 'Messages and websites that pretend to be someone you trust.',
    icon: Icons.link,
  ),
  Topic(
    id: 'banking',
    name: 'OTP and banking fraud',
    description: 'Keep your OTP, PIN and bank details to yourself.',
    icon: Icons.account_balance_outlined,
  ),
  Topic(
    id: 'upi',
    name: 'UPI and payments',
    description: 'QR codes, collect requests and payment tricks.',
    icon: Icons.qr_code_2,
  ),
  Topic(
    id: 'jobs',
    name: 'Job and internship scams',
    description: 'Fake offers, paid tasks and registration fees.',
    icon: Icons.work_outline,
  ),
  Topic(
    id: 'social',
    name: 'Social media and privacy',
    description: 'Privacy settings, digital footprint and what you share.',
    icon: Icons.privacy_tip_outlined,
  ),
  Topic(
    id: 'accounts',
    name: 'Passwords and accounts',
    description: 'Strong passwords, 2-step verification and recovery.',
    icon: Icons.lock_outline,
  ),
  Topic(
    id: 'gaming',
    name: 'Gaming safety',
    description: 'Free-currency scams, chats with strangers and in-game buys.',
    icon: Icons.sports_esports_outlined,
  ),
  Topic(
    id: 'ai',
    name: 'AI and deepfakes',
    description: 'Fake videos, cloned voices and AI misuse.',
    icon: Icons.auto_awesome_outlined,
  ),
  Topic(
    id: 'strangers',
    name: 'Online strangers',
    description: 'Fake profiles, grooming signs and staying in control.',
    icon: Icons.person_search_outlined,
  ),
  Topic(
    id: 'impersonation',
    name: 'Digital arrest and impersonation',
    description: 'Callers pretending to be police, courier or bank staff.',
    icon: Icons.local_police_outlined,
  ),
  Topic(
    id: 'parents',
    name: "Parents' corner",
    description: 'Keeping children safe and knowing how to talk about it.',
    icon: Icons.family_restroom,
  ),
];

Topic? topicById(String id) {
  for (final t in topics) {
    if (t.id == id) return t;
  }
  return null;
}

/// Icons for the "What do I do now?" action guides.
const guideIcons = <String, IconData>{
  'g_money': Icons.currency_rupee,
  'g_otp': Icons.password,
  'g_link': Icons.link_off,
  'g_hacked': Icons.lock_reset,
  'g_bullying': Icons.mood_bad_outlined,
  'g_suspicious': Icons.sms_outlined,
  'g_fake_profile': Icons.badge_outlined,
  'g_threat': Icons.gpp_maybe_outlined,
  'g_deepfake': Icons.auto_awesome_outlined,
};

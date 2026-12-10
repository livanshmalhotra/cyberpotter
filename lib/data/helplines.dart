import 'package:flutter/material.dart';

/// Official help channels. Cyber Potter never takes reports itself; it
/// guides people to these. Links are managed here, in one place.
class Helpline {
  const Helpline({
    required this.id,
    required this.name,
    required this.description,
    required this.value,
    required this.icon,
    this.isPhone = true,
  });

  final String id;
  final String name;
  final String description;

  /// A phone number, or a URL when [isPhone] is false.
  final String value;
  final IconData icon;
  final bool isPhone;

  String get display => isPhone ? value : value.replaceFirst(RegExp(r'^https?://'), '');
  String get actionLabel => isPhone ? 'Call $value' : 'Open website';
}

const helpline1930 = Helpline(
  id: '1930',
  name: 'National Cyber Crime Helpline',
  description:
      'For online financial fraud. Call as soon as you can: early reports give the best chance of stopping the money.',
  value: '1930',
  icon: Icons.phone_in_talk_outlined,
);

const cyberPortal = Helpline(
  id: 'portal',
  name: 'National Cyber Crime Reporting Portal',
  description:
      "The Government of India's official site for filing cybercrime complaints, including a section for crimes against women and children.",
  value: 'https://cybercrime.gov.in',
  icon: Icons.public,
  isPhone: false,
);

const emergency112 = Helpline(
  id: '112',
  name: 'Emergency',
  description: 'Police, fire or ambulance. Call 112 if anyone is in immediate danger.',
  value: '112',
  icon: Icons.local_hospital_outlined,
);

const childline1098 = Helpline(
  id: '1098',
  name: 'Childline',
  description: 'Free, 24x7 help for children who are in difficulty or at risk.',
  value: '1098',
  icon: Icons.child_care_outlined,
);

const women181 = Helpline(
  id: '181',
  name: 'Women Helpline',
  description: '24x7 support for women facing violence or harassment.',
  value: '181',
  icon: Icons.support_agent,
);

const chakshu = Helpline(
  id: 'chakshu',
  name: 'Sanchar Saathi (Chakshu)',
  description: 'Report suspected fraud calls, SMS and WhatsApp messages, even if you did not lose money.',
  value: 'https://sancharsaathi.gov.in',
  icon: Icons.sms_failed_outlined,
  isPhone: false,
);

const teleManas = Helpline(
  id: '14416',
  name: 'Tele-MANAS',
  description: "Free, 24x7 mental health support from the Government of India. It's okay to ask for help.",
  value: '14416',
  icon: Icons.psychology_outlined,
);

const allHelplines = <Helpline>[
  helpline1930,
  cyberPortal,
  emergency112,
  childline1098,
  women181,
  chakshu,
  teleManas,
];

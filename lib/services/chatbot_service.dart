import 'text_match.dart';

enum BotActionKind { openItem, report, call, web, expert, topic, whatHappened }

class BotAction {
  const BotAction(this.label, this.kind, [this.value]);
  final String label;
  final BotActionKind kind;

  /// An item id, topic id, phone number or URL, depending on [kind].
  final String? value;
}

class BotReply {
  const BotReply({
    required this.text,
    this.bullets = const [],
    this.actions = const [],
    this.escalate = false,
    this.suggestions = const [],
  });

  final String text;
  final List<String> bullets;
  final List<BotAction> actions;

  /// Serious situations: shown with a prominent route to official help.
  final bool escalate;
  final List<String> suggestions;
}

class _Intent {
  const _Intent(this.id, {required this.keywords, required this.reply, this.priority = 1});
  final String id;
  final List<String> keywords;
  final BotReply reply;
  final int priority;
}

const _call1930 = BotAction('Call 1930', BotActionKind.call, '1930');
const _call112 = BotAction('Call 112', BotActionKind.call, '112');
const _report = BotAction('How to report', BotActionKind.report);
const _expert = BotAction('Ask an expert', BotActionKind.expert);

const _defaultSuggestions = [
  'Is this message a scam?',
  'I shared my OTP',
  'My account got hacked',
  'Someone is bullying me',
];

/// A scripted chatbot built only on verified Cyber Potter guidance. It
/// doesn't generate advice, never claims to be law enforcement, says plainly
/// when it doesn't know, and routes serious cases to official help.
class ChatbotService {
  ChatbotService();

  BotReply greeting() => const BotReply(
        text:
            "Hi, I'm the Cyber Potter assistant. Tell me what happened in your own words, or pick one of these. I share checked safety guidance. I'm not the police, and I can't see your accounts.",
        suggestions: _defaultSuggestions,
      );

  static const _intents = <_Intent>[
    _Intent(
      'crisis',
      priority: 100,
      keywords: ['kill myself', 'suicide', 'end my life', 'hurt myself', 'want to die', 'self harm'],
      reply: BotReply(
        text:
            "I'm really sorry you're feeling this way. You deserve support right now, from a real person. Please reach out:",
        bullets: [
          'Tele-MANAS: call 14416 for free, private, 24x7 support.',
          'If you are in immediate danger, call 112.',
          'Tell someone you trust what you are going through.',
        ],
        actions: [BotAction('Call 14416', BotActionKind.call, '14416'), _call112],
        escalate: true,
      ),
    ),
    _Intent(
      'child',
      priority: 40,
      keywords: ['child abuse', 'grooming', 'groomed', 'my child', 'my son', 'my daughter', 'minor', 'student is'],
      reply: BotReply(
        text: "A child's safety comes first. If a child is in danger, get help now.",
        bullets: [
          'Call 112 if the child is in immediate danger.',
          'Childline 1098 is free and open 24x7.',
          "Save the evidence but don't forward it. Sharing images of children is itself a crime.",
          'Report at cybercrime.gov.in in the section for crimes against women and children.',
        ],
        actions: [BotAction('Call 1098', BotActionKind.call, '1098'), _call112, _report],
        escalate: true,
      ),
    ),
    _Intent(
      'threat',
      priority: 30,
      keywords: [
        'blackmail',
        'blackmailing',
        'sextortion',
        'threatening',
        'threat',
        'leak my photos',
        'leak my video',
        'private photos',
        'nude',
        'nudes',
        'video call recorded',
        'extortion',
      ],
      reply: BotReply(
        text: "That sounds frightening, and it's not your fault. This is a crime, and you can get help.",
        bullets: [
          "Stop replying and don't pay. Paying usually leads to more demands.",
          "Don't delete anything. Take screenshots.",
          'Tell someone you trust today.',
          'If you are in danger right now, call 112.',
        ],
        actions: [BotAction('Open the step-by-step guide', BotActionKind.openItem, 'g_threat'), _report, _call112],
        escalate: true,
      ),
    ),
    _Intent(
      'money',
      priority: 25,
      keywords: [
        'lost money',
        'money gone',
        'money was taken',
        'debited',
        'money deducted',
        'sent money',
        'paid a scammer',
        'paid scammer',
        'upi fraud',
        'money stolen',
        'fraud transaction',
        'transferred money',
        'got scammed',
        'cheated',
      ],
      reply: BotReply(
        text: 'Act fast: the first hours matter most. Do these now:',
        bullets: [
          'Call 1930, the National Cyber Crime Helpline.',
          'Call your bank on its official number and ask them to block your card and UPI.',
          'Save transaction IDs (UTR), screenshots and the scammer\'s number or UPI ID.',
          "Don't pay anyone who promises to recover the money for a fee.",
        ],
        actions: [_call1930, BotAction('Full guide', BotActionKind.openItem, 'g_money'), _report],
        escalate: true,
      ),
    ),
    _Intent(
      'otp',
      priority: 20,
      keywords: ['otp', 'shared otp', 'gave otp', 'one time password', 'shared my pin', 'card details', 'cvv'],
      reply: BotReply(
        text: 'If you shared an OTP, PIN or card details, act now. You may still stop any loss:',
        bullets: [
          "Call your bank's official number and ask them to block your card and pause transactions.",
          'Change your net banking password and UPI PIN from the official app.',
          'If money has already gone, call 1930.',
          "Remember: no bank, courier or government office ever asks for your OTP.",
        ],
        actions: [BotAction('Open the guide', BotActionKind.openItem, 'g_otp'), _call1930],
      ),
    ),
    _Intent(
      'digital_arrest',
      priority: 15,
      keywords: [
        'digital arrest',
        'cbi',
        'police call',
        'police video',
        'customs',
        'courier',
        'parcel',
        'narcotics',
        'drugs in parcel',
        'arrest warrant',
        'aadhaar misused',
      ],
      reply: BotReply(
        text: 'Real police never arrest anyone over a video call. "Digital arrest" is a scam.',
        bullets: [
          'Hang up, even if they threaten you.',
          "Don't transfer money or share Aadhaar, PAN or bank details.",
          'Tell a family member.',
          'If you sent money, call 1930 now.',
        ],
        actions: [BotAction('Read the alert', BotActionKind.openItem, 'a_digital_arrest'), _call1930],
      ),
    ),
    _Intent(
      'hacked',
      priority: 10,
      keywords: [
        'hacked',
        'hacker',
        'hack',
        'can\'t log in',
        'cant login',
        'password changed',
        'account taken',
        'compromised',
        'locked out',
        'someone logged in',
      ],
      reply: BotReply(
        text: "You can usually get a hacked account back. Here's where to start:",
        bullets: [
          "Use the app's official recovery or \"hacked account\" page. Search inside the app, not on Google.",
          'Warn friends that messages from your account may be fake.',
          "Once you're back in, turn on 2-step verification and sign out of other devices.",
          "Never pay anyone who offers to \"hack it back\".",
        ],
        actions: [BotAction('Step-by-step guide', BotActionKind.openItem, 'g_hacked')],
      ),
    ),
    _Intent(
      'bullying',
      priority: 10,
      keywords: [
        'bully',
        'bullying',
        'cyberbullying',
        'bullied',
        'troll',
        'trolling',
        'harass',
        'harassing',
        'harassment',
        'mean comments',
        'insulting',
        'humiliate',
        'making fun',
      ],
      reply: BotReply(
        text: "I'm sorry that's happening. It's not your fault, and you don't have to handle it alone.",
        bullets: [
          "Don't reply. Take screenshots first.",
          'Block and report the account in the app.',
          'Tell someone you trust: a parent, teacher or counsellor.',
          "If you're under 18, Childline 1098 is free and open 24x7.",
        ],
        actions: [BotAction('What to do, step by step', BotActionKind.openItem, 'g_bullying'), _expert],
      ),
    ),
    _Intent(
      'fake_profile',
      priority: 12,
      keywords: ['fake profile', 'fake account', 'impersonating', 'pretending to be me', 'using my photos', 'catfish'],
      reply: BotReply(
        text: "Platforms usually remove impersonation accounts when they're reported.",
        bullets: [
          'Screenshot the profile and its link.',
          'Report it as impersonation, and ask friends to report it too.',
          'Let people know on your real account.',
        ],
        actions: [BotAction('Open the guide', BotActionKind.openItem, 'g_fake_profile')],
      ),
    ),
    _Intent(
      'deepfake',
      priority: 12,
      keywords: ['deepfake', 'deep fake', 'morphed', 'fake video of me', 'ai video', 'voice clone', 'ai photo'],
      reply: BotReply(
        text: "A deepfake can be taken down. Save proof first, then report it.",
        bullets: [
          'Save links and screenshots before reporting.',
          'Report it to the platform as fake or non-consensual content.',
          "Don't engage with anyone using it to threaten you.",
        ],
        actions: [BotAction('Open the guide', BotActionKind.openItem, 'g_deepfake'), _report],
      ),
    ),
    _Intent(
      'link',
      priority: 6,
      keywords: ['link', 'clicked', 'url', 'website', 'phishing', 'is this link safe', 'opened a link', 'apk'],
      reply: BotReply(
        text: "I can't check links yet, and I'd never call one \"safe\". But these signs show a common scam pattern:",
        bullets: [
          'It pushes you to act right now.',
          "The address isn't the official website, or has extra words or hyphens.",
          'It asks for a password, OTP, card details or a payment.',
          "If you already clicked: close it, and change any password you typed.",
        ],
        actions: [BotAction('I clicked a link: what now?', BotActionKind.openItem, 'g_link')],
      ),
    ),
    _Intent(
      'suspicious',
      priority: 4,
      keywords: [
        'suspicious',
        'is this a scam',
        'is this real',
        'scam',
        'strange message',
        'strange call',
        'sms',
        'whatsapp',
        'unknown number',
        'message',
        'caller',
      ],
      reply: BotReply(
        text: 'Good instinct to check. Ask yourself:',
        bullets: [
          'Is it rushing me or scaring me?',
          'Is it asking for money, an OTP, a PIN or personal details?',
          'Did it come from an official sender?',
          'If any answer worries you, stop and check with the official app or number yourself.',
        ],
        actions: [
          BotAction('How to check a message', BotActionKind.openItem, 'g_suspicious'),
          BotAction('Report a fraud call or SMS', BotActionKind.web, 'https://sancharsaathi.gov.in'),
        ],
      ),
    ),
    _Intent(
      'job',
      priority: 8,
      keywords: ['job', 'internship', 'part time', 'task', 'work from home', 'salary', 'registration fee', 'recruiter'],
      reply: BotReply(
        text: 'Real employers never ask you to pay. Watch out for:',
        bullets: [
          "A job you didn't apply for, with very high pay.",
          'Fees for registration, training or "unlocking" earnings.',
          'Telegram or WhatsApp "task" groups.',
        ],
        actions: [
          BotAction('Read the job scam alert', BotActionKind.openItem, 'a_task_job'),
          BotAction('Job scam topic', BotActionKind.topic, 'jobs')
        ],
      ),
    ),
    _Intent(
      'loan',
      priority: 8,
      keywords: ['loan', 'loan app', 'recovery agent', 'instant loan'],
      reply: BotReply(
        text: 'Harassment by loan apps is a crime, and you are not alone.',
        bullets: [
          "Don't pay extra to make the threats stop.",
          'Save every message and call record.',
          'Tell your contacts that any messages about you are a scam.',
          "Report it at cybercrime.gov.in, and check the lender on RBI's Sachet portal.",
        ],
        actions: [
          _report,
          BotAction('RBI Sachet', BotActionKind.web, 'https://sachet.rbi.org.in'),
        ],
      ),
    ),
    _Intent(
      'upi',
      priority: 7,
      keywords: ['upi', 'qr', 'collect request', 'receive money', 'gpay', 'phonepe', 'paytm', 'upi pin'],
      reply: BotReply(
        text: 'One rule stops most UPI scams: you only enter your UPI PIN to send money, never to receive it.',
        bullets: [
          "Don't scan QR codes from strangers.",
          'Read the amount and name before entering your PIN.',
          'Use customer care only from inside the official app.',
        ],
        actions: [BotAction('Read the UPI alert', BotActionKind.openItem, 'a_upi_collect')],
      ),
    ),
    _Intent(
      'password',
      priority: 5,
      keywords: ['password', '2fa', 'two factor', 'two step', 'secure my account', 'strong password'],
      reply: BotReply(
        text: 'Two habits make the biggest difference:',
        bullets: [
          'Turn on 2-step verification for WhatsApp, email and social media.',
          'Use a long passphrase, and a different one for your email.',
        ],
        actions: [
          BotAction('2-step verification tip', BotActionKind.openItem, 't_2sv'),
          BotAction('Passwords topic', BotActionKind.topic, 'accounts')
        ],
      ),
    ),
    _Intent(
      'gaming',
      priority: 5,
      keywords: ['game', 'gaming', 'skins', 'diamonds', 'robux', 'free fire', 'bgmi', 'roblox', 'minecraft'],
      reply: BotReply(
        text: 'Free currency and skins are the most common gaming trap.',
        bullets: [
          'Only log in through the official game or store.',
          'Never share your password or OTP with teammates or "moderators".',
          'Someone in chat asking to move to another app? Block and report.',
        ],
        actions: [BotAction('Gaming safety', BotActionKind.topic, 'gaming')],
      ),
    ),
    _Intent(
      'report',
      priority: 6,
      keywords: ['report', 'complaint', 'fir', 'where to report', 'file a complaint', 'cybercrime'],
      reply: BotReply(
        text: "Cyber Potter doesn't take reports, but I'll point you to the right place:",
        bullets: [
          'Money lost: call 1930.',
          'Any cybercrime: file a complaint at cybercrime.gov.in.',
          'Fraud call or SMS: report it on Sanchar Saathi (Chakshu).',
          'In danger: call 112.',
        ],
        actions: [BotAction('Prepare your report', BotActionKind.report)],
      ),
    ),
    _Intent(
      'expert',
      priority: 3,
      keywords: ['expert', 'talk to someone', 'human', 'real person', 'counsellor', 'help me'],
      reply: BotReply(
        text:
            'You can send your question to a Cyber Potter expert. They help with lower-risk situations and point serious ones to official channels.',
        actions: [_expert, BotAction('What do I do now?', BotActionKind.whatHappened)],
      ),
    ),
    _Intent(
      'thanks',
      priority: 1,
      keywords: ['thanks', 'thank you', 'thank', 'ok thanks', 'shukriya', 'dhanyavad'],
      reply: BotReply(text: "You're welcome. Stay safe, and come back any time something feels off."),
    ),
    _Intent(
      'greeting',
      priority: 1,
      keywords: ['hi', 'hello', 'hey', 'namaste', 'hii'],
      reply: BotReply(
        text: 'Hello! What would you like help with?',
        suggestions: _defaultSuggestions,
      ),
    ),
  ];

  BotReply respond(String input) {
    final normalized = normalizeText(input);
    final tokens = tokenize(input);
    if (normalized.isEmpty) return greeting();

    _Intent? best;
    var bestScore = 0.0;
    for (final intent in _intents) {
      var hits = 0;
      for (final k in intent.keywords) {
        final kn = normalizeText(k);
        if (kn.contains(' ')) {
          if (normalized.contains(kn)) hits += 2;
        } else if (tokens
            .any((t) => t == kn || (kn.length >= 4 && fuzzyEquals(t, kn)) || (t.length >= 4 && kn.startsWith(t)))) {
          hits += 1;
        }
      }
      if (hits == 0) continue;
      final score = hits + intent.priority / 10;
      if (score > bestScore) {
        bestScore = score;
        best = intent;
      }
    }

    if (best == null) {
      return const BotReply(
        text:
            "I'm not sure I understood. I only share Cyber Potter's checked guidance, so I won't guess. Try one of these, or ask a human expert.",
        actions: [BotAction('What do I do now?', BotActionKind.whatHappened), _expert],
        suggestions: _defaultSuggestions,
      );
    }
    return best.reply;
  }
}

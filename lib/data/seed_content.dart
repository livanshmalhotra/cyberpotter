import '../models/content.dart';
import '../models/enums.dart';

// Launch content. In production this comes from the CMS through the content
// API; it is seeded locally here so the app runs end to end without a server.
// All guidance must be signed off by Cyber Potter's expert reviewer before
// public launch.

const _alertHeadings = <String, List<String>>{
  'en': [
    "What's happening",
    'How it works',
    'Warning signs',
    'What not to do',
    "If you've already interacted",
    'Where to report',
  ],
  'hi': [
    'क्या हो रहा है',
    'यह कैसे काम करता है',
    'चेतावनी के संकेत',
    'क्या न करें',
    'अगर आप जवाब दे चुके हैं',
    'कहाँ शिकायत करें',
  ],
};

ItemText _alert({
  String lang = 'en',
  required String title,
  required String summary,
  required String happening,
  required List<String> how,
  required List<String> signs,
  required List<String> dont,
  required List<String> ifInteracted,
  required String report,
}) {
  final h = _alertHeadings[lang]!;
  return ItemText(title: title, summary: summary, sections: [
    ContentSection(h[0], body: happening),
    ContentSection(h[1], bullets: how),
    ContentSection(h[2], bullets: signs, tone: SectionTone.caution),
    ContentSection(h[3], bullets: dont, tone: SectionTone.caution),
    ContentSection(h[4], bullets: ifInteracted, tone: SectionTone.action),
    ContentSection(h[5], body: report),
  ]);
}

ItemText _guide({
  required String title,
  required String summary,
  required List<String> now,
  List<String> dont = const [],
  List<String> evidence = const [],
  List<String> secure = const [],
  List<String> contact = const [],
  required String report,
}) {
  return ItemText(title: title, summary: summary, sections: [
    ContentSection('Do this right now', bullets: now, tone: SectionTone.action),
    if (dont.isNotEmpty) ContentSection('What not to do', bullets: dont, tone: SectionTone.caution),
    if (evidence.isNotEmpty) ContentSection('Save this evidence', bullets: evidence),
    if (secure.isNotEmpty) ContentSection('Secure your accounts', bullets: secure),
    if (contact.isNotEmpty) ContentSection('Who to contact', bullets: contact),
    ContentSection('Where to report', body: report),
  ]);
}

const _teens = Audience(ageBands: {AgeBand.a11to13, AgeBand.a14to15, AgeBand.a16to18, AgeBand.a19to25});

List<ContentItem> buildSeedContent(DateTime now) {
  DateTime ago(int days) => now.subtract(Duration(days: days));

  return [
    // ───────────────────────────── Scam alerts ─────────────────────────────
    ContentItem(
      id: 'a_kyc',
      type: ContentType.alert,
      categoryId: 'banking',
      severity: Severity.urgent,
      updatedAt: ago(1),
      relatedId: 'g_link',
      keywords: ['kyc', 'bank', 'sms', 'account blocked', 'link', 'pan', 'aadhaar', 'update'],
      text: {
        'en': _alert(
          title: 'Fake "KYC update" messages',
          summary:
              'An SMS or WhatsApp says your bank account will be blocked today unless you update KYC through a link.',
          happening:
              'Scammers are sending messages that look like they come from your bank. They say your account, card or UPI will be blocked within hours unless you "update KYC" by tapping a link or calling a number.',
          how: [
            'The link opens a website that looks like your bank.',
            'It asks for your customer ID, password, card details or OTP.',
            'Scammers use these details right away to take money from your account.',
          ],
          signs: [
            'Pressure to act "today" or "within 24 hours".',
            'A link that is not your bank\'s official website.',
            'A message from a normal mobile number instead of your bank\'s sender name.',
            'Spelling mistakes or odd wording.',
          ],
          dont: [
            'Don\'t tap the link or call the number in the message.',
            'Don\'t share your OTP, PIN, password or card details with anyone.',
            'Don\'t install any app the message or caller asks you to install.',
          ],
          ifInteracted: [
            'If money has left your account, call 1930 now.',
            'Call your bank on the number printed on your card or in the official app, and ask them to block your card and account access.',
            'Change your net banking password from the official app.',
            'Keep the message and take screenshots as evidence.',
          ],
          report:
              'Report the message on Sanchar Saathi (Chakshu). If you lost money, call 1930 and file a complaint at cybercrime.gov.in.',
        ),
        'hi': _alert(
          lang: 'hi',
          title: 'नकली "KYC अपडेट" मैसेज',
          summary: 'SMS या WhatsApp पर कहा जाता है कि लिंक से KYC अपडेट न करने पर आज ही आपका बैंक खाता बंद हो जाएगा।',
          happening:
              'ठग ऐसे मैसेज भेज रहे हैं जो आपके बैंक से आए हुए लगते हैं। उनमें लिखा होता है कि कुछ ही घंटों में आपका खाता, कार्ड या UPI बंद हो जाएगा, जब तक आप लिंक पर टैप करके या किसी नंबर पर कॉल करके "KYC अपडेट" नहीं करते।',
          how: [
            'लिंक एक ऐसी वेबसाइट खोलता है जो आपके बैंक जैसी दिखती है।',
            'वह आपकी कस्टमर ID, पासवर्ड, कार्ड की जानकारी या OTP माँगती है।',
            'ठग इस जानकारी से तुरंत आपके खाते से पैसे निकाल लेते हैं।',
          ],
          signs: [
            '"आज ही" या "24 घंटे के अंदर" कुछ करने का दबाव।',
            'ऐसा लिंक जो आपके बैंक की आधिकारिक वेबसाइट नहीं है।',
            'बैंक के नाम की जगह किसी आम मोबाइल नंबर से आया मैसेज।',
          ],
          dont: [
            'मैसेज में दिए लिंक पर टैप न करें और उस नंबर पर कॉल न करें।',
            'अपना OTP, PIN, पासवर्ड या कार्ड की जानकारी किसी को न बताएँ।',
            'मैसेज या कॉल करने वाले के कहने पर कोई ऐप इंस्टॉल न करें।',
          ],
          ifInteracted: [
            'अगर खाते से पैसे कट गए हैं, तो तुरंत 1930 पर कॉल करें।',
            'कार्ड पर छपे नंबर या आधिकारिक ऐप से बैंक को कॉल करें और कार्ड व खाता ब्लॉक करवाएँ।',
            'आधिकारिक ऐप से अपना नेट बैंकिंग पासवर्ड बदलें।',
            'मैसेज संभालकर रखें और सबूत के लिए स्क्रीनशॉट लें।',
          ],
          report:
              'मैसेज की शिकायत संचार साथी (चक्षु) पर करें। पैसे गए हैं तो 1930 पर कॉल करें और cybercrime.gov.in पर शिकायत दर्ज करें।',
        ),
      },
    ),
    ContentItem(
      id: 'a_digital_arrest',
      type: ContentType.alert,
      categoryId: 'impersonation',
      severity: Severity.urgent,
      updatedAt: ago(2),
      relatedId: 'g_money',
      keywords: [
        'digital arrest',
        'police',
        'cbi',
        'customs',
        'courier',
        'parcel',
        'video call',
        'drugs',
        'ed',
        'narcotics'
      ],
      text: {
        'en': _alert(
          title: '"Digital arrest" video calls',
          summary:
              'Callers pretending to be police, CBI or customs say you are under "digital arrest" and must pay to clear your name.',
          happening:
              'A caller says a parcel in your name contains drugs or fake passports, or that your Aadhaar was used in a crime. They move you to a video call with people in uniform, tell you not to speak to anyone, and demand money to "verify" or "settle" the case.',
          how: [
            'It often starts with an automated call about a courier, phone number or bank account.',
            'You are "transferred" to a fake officer who shows fake ID or documents.',
            'They keep you on camera for hours so you can\'t check with family.',
            'They ask you to move money to a "safe" or "RBI verification" account.',
          ],
          signs: [
            'Real police never arrest anyone over a video call. "Digital arrest" does not exist in Indian law.',
            'Being told to keep it secret from family.',
            'Threats of immediate arrest if you hang up.',
            'Any request to transfer money to "verify" your account.',
          ],
          dont: [
            'Don\'t stay on the call. Hang up.',
            'Don\'t transfer money or share Aadhaar, PAN or bank details.',
            'Don\'t install screen-sharing apps.',
          ],
          ifInteracted: [
            'If you sent money, call 1930 immediately.',
            'Tell a family member or friend what happened.',
            'Save the caller\'s number, screenshots and any transaction IDs.',
          ],
          report: 'Call 1930 and file a complaint at cybercrime.gov.in. Report the number on Sanchar Saathi (Chakshu).',
        ),
        'hi': _alert(
          lang: 'hi',
          title: '"डिजिटल अरेस्ट" वीडियो कॉल',
          summary:
              'पुलिस, CBI या कस्टम अधिकारी बनकर ठग कहते हैं कि आप "डिजिटल अरेस्ट" में हैं और नाम साफ़ करने के लिए पैसे देने होंगे।',
          happening:
              'कॉल करने वाला कहता है कि आपके नाम के पार्सल में ड्रग्स हैं या आपके आधार का इस्तेमाल किसी अपराध में हुआ है। फिर वीडियो कॉल पर वर्दी पहने लोग आते हैं, किसी से बात न करने को कहते हैं, और केस "निपटाने" के लिए पैसे माँगते हैं।',
          how: [
            'शुरुआत अक्सर कूरियर या बैंक खाते के बारे में एक ऑटोमेटेड कॉल से होती है।',
            'आपको एक नकली अधिकारी से जोड़ा जाता है जो नकली पहचान पत्र दिखाता है।',
            'वे आपको घंटों कैमरे पर रखते हैं ताकि आप परिवार से बात न कर सकें।',
          ],
          signs: [
            'असली पुलिस वीडियो कॉल पर किसी को गिरफ़्तार नहीं करती। "डिजिटल अरेस्ट" जैसा कुछ नहीं होता।',
            'परिवार से बात छिपाने को कहा जाना।',
            'पैसे "वेरिफ़ाई" करने के लिए ट्रांसफ़र करने को कहा जाना।',
          ],
          dont: [
            'कॉल पर न रुकें। फ़ोन काट दें।',
            'पैसे ट्रांसफ़र न करें और आधार, PAN या बैंक की जानकारी न दें।',
            'स्क्रीन शेयर करने वाले ऐप इंस्टॉल न करें।',
          ],
          ifInteracted: [
            'अगर पैसे भेज दिए हैं, तो तुरंत 1930 पर कॉल करें।',
            'परिवार के किसी सदस्य या दोस्त को बताएँ।',
            'नंबर, स्क्रीनशॉट और ट्रांज़ैक्शन ID संभालकर रखें।',
          ],
          report:
              '1930 पर कॉल करें और cybercrime.gov.in पर शिकायत दर्ज करें। नंबर की शिकायत संचार साथी (चक्षु) पर करें।',
        ),
      },
    ),
    ContentItem(
      id: 'a_task_job',
      type: ContentType.alert,
      categoryId: 'jobs',
      severity: Severity.important,
      updatedAt: ago(3),
      relatedId: 'g_money',
      audience: const Audience(userTypes: {UserType.student, UserType.youngAdult, UserType.general}),
      keywords: [
        'job',
        'part time',
        'task',
        'telegram',
        'whatsapp',
        'like videos',
        'review',
        'work from home',
        'deposit'
      ],
      text: {
        'en': _alert(
          title: 'Paid "task" jobs on WhatsApp and Telegram',
          summary:
              'Strangers offer easy money for liking videos or writing reviews, then ask you to deposit money to "unlock" your earnings.',
          happening:
              'You get a message offering ₹3,000–₹5,000 a day for simple tasks. The first few tasks pay small amounts so it feels real. Then you\'re added to a Telegram group and asked to "invest" or "prepay" to get bigger tasks. Your money is never returned.',
          how: [
            'Small early payouts build trust.',
            'A fake dashboard shows growing earnings you can\'t withdraw.',
            'Each withdrawal attempt needs a new "tax" or "fee".',
          ],
          signs: [
            'A job you never applied for.',
            'Pay that is far too high for the work.',
            'Any request to pay money to get or keep a job.',
          ],
          dont: [
            'Never pay to get a job or to withdraw earnings.',
            'Don\'t share your bank or UPI details with a "recruiter".',
            'Don\'t send more money to "recover" what you lost.',
          ],
          ifInteracted: [
            'If you paid, call 1930 as soon as possible.',
            'Save chats, group names, UPI IDs and transaction IDs.',
            'Block and report the accounts in the app.',
          ],
          report: 'Call 1930 and file a complaint at cybercrime.gov.in.',
        ),
      },
    ),
    ContentItem(
      id: 'a_upi_collect',
      type: ContentType.alert,
      categoryId: 'upi',
      severity: Severity.important,
      updatedAt: ago(5),
      relatedId: 'g_money',
      keywords: ['upi', 'collect request', 'receive money', 'qr', 'pin', 'olx', 'refund', 'gpay', 'phonepe', 'paytm'],
      text: {
        'en': _alert(
          title: '"Scan to receive money" UPI tricks',
          summary:
              'A buyer or "refund agent" sends a QR code or payment request and says entering your PIN will credit money to you.',
          happening:
              'When you sell something online or wait for a refund, someone sends a QR code or a UPI request. They say you\'ll receive money once you enter your PIN. In fact, entering the PIN sends money out of your account.',
          how: [
            'Scammers pose as buyers, delivery staff or customer-care agents.',
            'They send a "collect request" or QR code that is really a payment.',
            'They rush you so you don\'t read the screen carefully.',
          ],
          signs: [
            'Being asked to enter your UPI PIN to receive money.',
            'A "refund" that needs you to scan something.',
            'A buyer who agrees to your price without any questions and is in a hurry.',
          ],
          dont: [
            'You never need your UPI PIN to receive money. Don\'t enter it.',
            'Don\'t scan QR codes sent by strangers.',
            'Don\'t search for "customer care" numbers on the internet. Use the official app.',
          ],
          ifInteracted: [
            'Call 1930 straight away if money left your account.',
            'Report the transaction in your UPI app\'s help section.',
            'Save the UPI ID, phone number and transaction ID.',
          ],
          report: 'Call 1930 and file a complaint at cybercrime.gov.in.',
        ),
      },
    ),
    ContentItem(
      id: 'a_gaming_currency',
      type: ContentType.alert,
      categoryId: 'gaming',
      severity: Severity.important,
      updatedAt: ago(6),
      relatedId: 'g_hacked',
      audience: _teens,
      keywords: ['game', 'gaming', 'free diamonds', 'uc', 'skins', 'robux', 'free fire', 'bgmi', 'roblox', 'minecraft'],
      text: {
        'en': _alert(
          title: '"Free diamonds and skins" links',
          summary:
              'Links promising free game currency or rare skins steal your game account and sometimes your parents\' payment details.',
          happening:
              'Posts, comments and in-game chats share links for free diamonds, UC, Robux or skins. The site asks you to log in with your game or social account, or to "verify" with a parent\'s card. Then your account is taken over.',
          how: [
            'A fake site copies the look of the game\'s login page.',
            'It asks for your password or a one-time code.',
            'Some ask you to install an app or pay a small "verification fee".',
          ],
          signs: [
            'Anything that offers free paid currency.',
            'A website that isn\'t the official game store.',
            'Requests for your password, OTP or a card number.',
          ],
          dont: [
            'Don\'t log in through links in chats or comments.',
            'Don\'t share your password or OTP with "teammates" or "moderators".',
            'Don\'t use a parent\'s card without asking them.',
          ],
          ifInteracted: [
            'Change your game and email passwords now.',
            'Turn on 2-step verification.',
            'Tell a parent or trusted adult, especially if a card was used.',
          ],
          report: 'Report the account or link inside the game. If money was taken, call 1930 with a parent.',
        ),
      },
    ),
    ContentItem(
      id: 'a_voice_clone',
      type: ContentType.alert,
      categoryId: 'ai',
      severity: Severity.important,
      updatedAt: ago(8),
      relatedId: 'g_deepfake',
      keywords: ['voice', 'ai', 'clone', 'deepfake', 'family emergency', 'accident', 'relative', 'urgent money'],
      text: {
        'en': _alert(
          title: 'AI voice calls from "family"',
          summary:
              'Scammers use AI to copy a relative\'s voice and call asking for urgent money after an "accident" or "arrest".',
          happening:
              'With just a few seconds of someone\'s voice from social media, AI tools can create a convincing copy. Scammers call parents and grandparents, crying or panicking, and ask for money to be sent right away.',
          how: [
            'The call comes from an unknown number, often late at night.',
            'The "relative" says they can\'t talk long and asks you not to tell anyone.',
            'A second person may join, claiming to be a police officer or doctor.',
          ],
          signs: [
            'Extreme urgency and secrecy.',
            'A new or unknown number.',
            'The caller avoids questions only the real person would know.',
          ],
          dont: [
            'Don\'t send money during the call.',
            'Don\'t share OTPs or bank details.',
          ],
          ifInteracted: [
            'Hang up and call your relative on the number you already have.',
            'Agree a family "safe word" to use in emergencies.',
            'If you sent money, call 1930 immediately.',
          ],
          report: 'Call 1930 if money was sent, and file a complaint at cybercrime.gov.in.',
        ),
      },
    ),
    ContentItem(
      id: 'a_electricity',
      type: ContentType.alert,
      categoryId: 'phishing',
      severity: Severity.info,
      updatedAt: ago(12),
      relatedId: 'g_link',
      keywords: ['electricity', 'bill', 'power cut', 'disconnection', 'sms', 'apk', 'app'],
      text: {
        'en': _alert(
          title: 'Electricity "disconnection tonight" SMS',
          summary:
              'A message says your power will be cut tonight because of an unpaid bill and gives a number to call.',
          happening:
              'The caller asks you to pay a small amount through a link or to install an app to "update" your bill. The app lets them see your screen and read your OTPs.',
          how: [
            'Fear of losing power makes people act quickly.',
            'A "small" payment link collects your card details.',
            'Screen-sharing apps give scammers control of your phone.',
          ],
          signs: [
            'Sent from a personal mobile number.',
            'Threatens disconnection the same night.',
            'Asks you to install an app.',
          ],
          dont: [
            'Don\'t call the number in the SMS.',
            'Don\'t install apps a caller suggests.',
          ],
          ifInteracted: [
            'Uninstall any app you installed and restart your phone.',
            'Call your bank to block your card if you entered its details.',
            'Check your bill on the electricity board\'s official app or website.',
          ],
          report: 'Report the SMS on Sanchar Saathi (Chakshu). If money was taken, call 1930.',
        ),
      },
    ),

    // ───────────────────────────── Quick tips ─────────────────────────────
    ContentItem(
      id: 't_otp',
      type: ContentType.tip,
      categoryId: 'banking',
      updatedAt: ago(4),
      keywords: ['otp', 'one time password', 'code', 'bank', 'share'],
      text: {
        'en': const ItemText(
          title: 'Never share your OTP',
          summary: 'No bank, courier or government office will ever ask for your OTP. If someone does, it is a scam.',
          sections: [
            ContentSection('Why it matters',
                body: 'An OTP is the final key to your account. Whoever has it can approve payments or log in as you.'),
            ContentSection('What to do', tone: SectionTone.action, bullets: [
              'Read the whole OTP message. It often says what the code is for.',
              'If anyone asks for it, hang up.',
              'Call the official number yourself, from the bank\'s app or the back of your card.',
            ]),
          ],
        ),
        'hi': const ItemText(
          title: 'अपना OTP कभी न बताएँ',
          summary: 'कोई बैंक, कूरियर या सरकारी दफ़्तर आपका OTP कभी नहीं माँगता। अगर कोई माँगे, तो यह धोखा है।',
          sections: [
            ContentSection('यह क्यों ज़रूरी है',
                body:
                    'OTP आपके खाते की आख़िरी चाबी है। जिसके पास यह है, वह आपके नाम से पेमेंट कर सकता है या लॉग इन कर सकता है।'),
            ContentSection('क्या करें', tone: SectionTone.action, bullets: [
              'पूरा OTP मैसेज पढ़ें। उसमें अक्सर लिखा होता है कि कोड किस काम का है।',
              'अगर कोई इसे माँगे, तो फ़ोन काट दें।',
              'बैंक के ऐप या कार्ड के पीछे लिखे आधिकारिक नंबर पर ख़ुद कॉल करें।',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 't_link',
      type: ContentType.tip,
      categoryId: 'phishing',
      updatedAt: ago(6),
      keywords: ['link', 'url', 'website', 'phishing', 'check'],
      text: {
        'en': const ItemText(
          title: 'Check the link before you tap',
          summary:
              'Fake sites use tiny changes like "sbi-kyc-update.in". When unsure, type the official address yourself.',
          sections: [
            ContentSection('Look closely', bullets: [
              'Read the full web address, not just the start.',
              'Watch for extra words, hyphens or swapped letters.',
              'A padlock icon does not mean a site is genuine.',
            ]),
            ContentSection('Safer habit',
                tone: SectionTone.action,
                body: 'Open the official app or type the address you know. Don\'t log in through links in messages.'),
          ],
        ),
      },
    ),
    ContentItem(
      id: 't_2sv',
      type: ContentType.tip,
      categoryId: 'accounts',
      updatedAt: ago(9),
      keywords: ['2fa', 'two factor', 'two step', 'verification', 'password', 'security'],
      text: {
        'en': const ItemText(
          title: 'Turn on 2-step verification',
          summary:
              'Add a second check to WhatsApp, email and social media. A stolen password alone can\'t open your account.',
          sections: [
            ContentSection('Where to find it', tone: SectionTone.action, bullets: [
              'WhatsApp: Settings → Account → Two-step verification.',
              'Instagram: Settings → Accounts Centre → Password and security.',
              'Gmail: Google Account → Security → 2-Step Verification.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 't_passphrase',
      type: ContentType.tip,
      categoryId: 'accounts',
      updatedAt: ago(10),
      keywords: ['password', 'passphrase', 'strong password'],
      text: {
        'en': const ItemText(
          title: 'Use a passphrase, not a password',
          summary: 'Three or four random words, like "mango-river-cycle-blue", are long, strong and easy to remember.',
          sections: [
            ContentSection('Good habits', bullets: [
              'Use a different password for your email. It can reset everything else.',
              'Avoid names, birthdays and phone numbers.',
              'A password manager can remember them for you.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 't_upi_pin',
      type: ContentType.tip,
      categoryId: 'upi',
      updatedAt: ago(3),
      keywords: ['upi', 'pin', 'receive', 'qr'],
      text: {
        'en': const ItemText(
          title: 'UPI PIN means money is leaving',
          summary: 'You only enter your UPI PIN to send money, never to receive it.',
          sections: [
            ContentSection('Remember', tone: SectionTone.action, bullets: [
              'Receiving money needs nothing from you.',
              'Read the amount and the name before you enter your PIN.',
              'Don\'t scan QR codes from strangers.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 't_callback',
      type: ContentType.tip,
      categoryId: 'impersonation',
      updatedAt: ago(7),
      audience: const Audience(userTypes: {UserType.senior, UserType.parent, UserType.general}),
      keywords: ['call', 'caller', 'verify', 'bank', 'police', 'customer care'],
      text: {
        'en': const ItemText(
          title: 'Hang up and call back yourself',
          summary:
              'If a caller says they\'re from a bank or the police, hang up and call the official number you already know.',
          sections: [
            ContentSection('Why it works',
                body:
                    'Scammers can fake the name or number that shows on your screen. Calling back on a number you trust puts you in control.'),
          ],
        ),
      },
    ),
    ContentItem(
      id: 't_footprint',
      type: ContentType.tip,
      categoryId: 'social',
      updatedAt: ago(5),
      audience: _teens,
      keywords: ['privacy', 'post', 'social media', 'location', 'instagram', 'snapchat', 'footprint'],
      text: {
        'en': const ItemText(
          title: 'Think before you post',
          summary:
              'School name, uniform, live location and daily routine can tell strangers exactly where to find you.',
          sections: [
            ContentSection('Quick check', tone: SectionTone.action, bullets: [
              'Set your account to private.',
              'Turn off live location sharing.',
              'Post holiday photos after you\'re back home.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 't_talk_kids',
      type: ContentType.tip,
      categoryId: 'parents',
      updatedAt: ago(11),
      audience: const Audience(userTypes: {UserType.parent, UserType.teacher}),
      keywords: ['child', 'kids', 'parent', 'talk', 'conversation'],
      text: {
        'en': const ItemText(
          title: 'Make it safe to tell you',
          summary: 'Children hide problems when they fear losing their phone. Promise to help first, not punish.',
          sections: [
            ContentSection('Try saying', bullets: [
              '"If anything online ever feels wrong, you can tell me and you won\'t be in trouble."',
              '"Has anyone online asked you to keep a secret?"',
            ]),
          ],
        ),
      },
    ),

    // ───────────────────────────── Cyber Shorts ─────────────────────────────
    ContentItem(
      id: 's_fake_profile',
      type: ContentType.short,
      categoryId: 'strangers',
      updatedAt: ago(2),
      readMinutes: 1,
      keywords: ['fake profile', 'fake account', 'stranger', 'catfish'],
      text: {
        'en': const ItemText(
          title: 'Spot a fake profile in 20 seconds',
          summary: 'Four quick checks before you accept a request.',
          frames: [
            'New follow request from someone you don\'t know?',
            'Check 1: Is the account brand new, with very few posts?',
            'Check 2: Do the photos look like a model or a stock image?',
            'Check 3: Do you share no real-life friends?',
            'Check 4: Are they moving fast to private chat or asking for photos?',
            'Two or more yes answers? Don\'t accept. Block and report.',
          ],
        ),
      },
    ),
    ContentItem(
      id: 's_digital_arrest',
      type: ContentType.short,
      categoryId: 'impersonation',
      updatedAt: ago(3),
      readMinutes: 1,
      keywords: ['digital arrest', 'police', 'video call'],
      text: {
        'en': const ItemText(
          title: 'Digital arrest, explained',
          summary: 'Why real police never arrest you on a video call.',
          frames: [
            'A video call. Someone in uniform says you\'re under "digital arrest".',
            'Here\'s the truth: there is no such thing as a digital arrest.',
            'Police don\'t investigate over WhatsApp or Skype.',
            'And they never ask you to transfer money to "verify" your account.',
            'Hang up. Tell family. If you paid, call 1930 right away.',
          ],
        ),
      },
    ),
    ContentItem(
      id: 's_upi_pin',
      type: ContentType.short,
      categoryId: 'upi',
      updatedAt: ago(4),
      readMinutes: 1,
      keywords: ['upi', 'pin', 'qr'],
      text: {
        'en': const ItemText(
          title: 'UPI PIN = sending money',
          summary: 'The one rule that stops most UPI scams.',
          frames: [
            '"Scan this QR to receive your refund."',
            'Stop. Receiving money never needs your PIN.',
            'If an app asks for your PIN, money is about to leave your account.',
            'Read the amount. Read the name. Then decide.',
          ],
        ),
      },
    ),
    ContentItem(
      id: 's_gaming',
      type: ContentType.short,
      categoryId: 'gaming',
      updatedAt: ago(5),
      readMinutes: 1,
      audience: _teens,
      keywords: ['gaming', 'game', 'teens', 'chat'],
      text: {
        'en': const ItemText(
          title: 'Safe gaming for teens',
          summary: 'Play hard, stay safe.',
          frames: [
            'Free diamonds? Free skins? It\'s a trap.',
            'Your password is yours. Not your squad\'s, not a "moderator\'s".',
            'Someone in chat asking to move to another app? Red flag.',
            'Anything feels off? Mute, block, report, and tell someone you trust.',
          ],
        ),
      },
    ),
    ContentItem(
      id: 's_loan_app',
      type: ContentType.short,
      categoryId: 'phishing',
      updatedAt: ago(7),
      readMinutes: 1,
      keywords: ['loan', 'loan app', 'threat', 'harassment', 'recovery'],
      text: {
        'en': const ItemText(
          title: 'Threatened by a loan app?',
          summary: 'What to do when instant-loan apps harass you.',
          frames: [
            'Instant loan, no documents. Then threats, and morphed photos sent to your contacts.',
            'You are not alone, and this is a crime.',
            'Don\'t pay more to make it stop. It usually doesn\'t.',
            'Save every message. Tell your contacts it\'s a scam.',
            'Report it at cybercrime.gov.in. Check the lender on RBI\'s Sachet portal.',
          ],
        ),
      },
    ),

    // ───────────────────────────── Deep-dive articles ─────────────────────────────
    ContentItem(
      id: 'ar_bullying',
      type: ContentType.article,
      categoryId: 'bullying',
      updatedAt: ago(14),
      readMinutes: 4,
      keywords: ['bullying', 'cyberbullying', 'troll', 'harassment', 'mean', 'friend'],
      text: {
        'en': const ItemText(
          title: 'Understanding cyberbullying',
          summary: 'What it looks like, why it hurts, and how to stop it, for yourself or a friend.',
          sections: [
            ContentSection('What counts as cyberbullying',
                body:
                    'Repeated, hurtful behaviour online: mean comments, spreading rumours, leaving someone out of groups on purpose, sharing embarrassing photos, or making fake accounts to mock someone.'),
            ContentSection('It is not your fault',
                body: 'Bullying says more about the person doing it than about you. You deserve to feel safe online.'),
            ContentSection('What helps', tone: SectionTone.action, bullets: [
              'Don\'t reply. Bullies want a reaction.',
              'Take screenshots before you block, so you have proof.',
              'Block and report the account in the app.',
              'Tell a trusted adult: a parent, teacher or counsellor.',
            ]),
            ContentSection('If a friend is being bullied', bullets: [
              'Message them privately to check in.',
              'Don\'t share or like the hurtful post.',
              'Offer to go with them to talk to an adult.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 'ar_phishing',
      type: ContentType.article,
      categoryId: 'phishing',
      updatedAt: ago(16),
      readMinutes: 5,
      requiresLogin: true,
      keywords: ['phishing', 'email', 'sms', 'link', 'fake website', 'smishing', 'vishing'],
      text: {
        'en': const ItemText(
          title: 'How phishing really works',
          summary: 'The psychology behind fake messages, and a simple 3-step check you can use on anything.',
          sections: [
            ContentSection('The trick',
                body:
                    'Phishing messages create a feeling such as fear, excitement or urgency, so you act before you think. They pretend to be a bank, delivery company, employer or friend.'),
            ContentSection('Common forms', bullets: [
              'SMS ("smishing"): fake delivery, KYC or bill messages.',
              'Calls ("vishing"): fake bank or police officers.',
              'Email: fake invoices, prizes or account warnings.',
              'Social media: fake giveaways and hacked friends\' accounts.',
            ]),
            ContentSection('The 3-step check', tone: SectionTone.action, bullets: [
              'Pause: is this pushing me to act right now?',
              'Check: did it come from an official sender or address?',
              'Verify: open the official app or call the number I already know.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 'ar_footprint',
      type: ContentType.article,
      categoryId: 'social',
      updatedAt: ago(18),
      readMinutes: 4,
      requiresLogin: true,
      keywords: ['digital footprint', 'privacy', 'social media', 'settings'],
      text: {
        'en': const ItemText(
          title: 'Your digital footprint',
          summary: 'Everything you post leaves a trail. Here\'s how to keep yours clean and under control.',
          sections: [
            ContentSection('What is a digital footprint',
                body:
                    'Posts, comments, likes, tagged photos and even deleted messages that someone screenshotted. Colleges and employers sometimes look.'),
            ContentSection('Take control', tone: SectionTone.action, bullets: [
              'Search your own name and see what shows up.',
              'Review old posts and archive anything you\'d not want shared.',
              'Turn on tag approval so you choose what appears on your profile.',
              'Check which apps are connected to your accounts and remove old ones.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 'ar_deepfakes',
      type: ContentType.article,
      categoryId: 'ai',
      updatedAt: ago(20),
      readMinutes: 5,
      requiresLogin: true,
      keywords: ['deepfake', 'ai', 'morphed', 'fake video', 'voice clone'],
      text: {
        'en': const ItemText(
          title: 'Deepfakes and AI misuse',
          summary: 'How AI can fake faces and voices, the signs to look for, and what to do if it happens to you.',
          sections: [
            ContentSection('What they are',
                body:
                    'Deepfakes are videos, images or audio made with AI to show someone saying or doing something they never did.'),
            ContentSection('Signs to look for', tone: SectionTone.caution, bullets: [
              'Odd blinking, blurry edges around the face, or lips that don\'t match the words.',
              'Lighting on the face that doesn\'t match the background.',
              'A voice that sounds flat or skips.',
              'Detection is getting harder, so always check the source.',
            ]),
            ContentSection('If you are targeted', tone: SectionTone.action, bullets: [
              'Don\'t engage with or pay anyone threatening to share it.',
              'Save links and screenshots.',
              'Report it on the platform and at cybercrime.gov.in.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 'ar_after_breach',
      type: ContentType.article,
      categoryId: 'accounts',
      updatedAt: ago(15),
      readMinutes: 4,
      requiresLogin: true,
      keywords: ['breach', 'leak', 'password', 'hacked', 'data leak'],
      text: {
        'en': const ItemText(
          title: 'After a data leak: secure your accounts',
          summary: 'Heard your details were in a leak? A calm, 15-minute checklist.',
          sections: [
            ContentSection('Start with email', tone: SectionTone.action, bullets: [
              'Change your email password first. It can reset your other accounts.',
              'Turn on 2-step verification.',
              'Check "recent activity" and sign out of devices you don\'t recognise.',
            ]),
            ContentSection('Then', bullets: [
              'Change any password you reused anywhere else.',
              'Be extra careful with calls and messages that mention your details. Scammers use leaked data to sound real.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 'ar_parents_talk',
      type: ContentType.article,
      categoryId: 'parents',
      updatedAt: ago(13),
      readMinutes: 6,
      requiresLogin: true,
      audience: const Audience(userTypes: {UserType.parent, UserType.teacher}),
      keywords: ['parent', 'child', 'parental controls', 'screen time', 'talk'],
      text: {
        'en': const ItemText(
          title: 'Talking to your child about online safety',
          summary: 'Age-by-age conversation starters, and the settings worth turning on together.',
          sections: [
            ContentSection('Ages 8–12', bullets: [
              'Use apps and games together and ask them to teach you.',
              'Agree simple rules: no sharing your school name, address or photos with strangers.',
            ]),
            ContentSection('Ages 13–18', bullets: [
              'Talk about privacy settings, fake profiles and pressure to share photos.',
              'Ask open questions and listen more than you speak.',
            ]),
            ContentSection('Set up together', tone: SectionTone.action, bullets: [
              'Private accounts and approved followers only.',
              'Purchase approvals in app stores.',
              'Use the parental controls built into the device.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 'ar_strangers',
      type: ContentType.article,
      categoryId: 'strangers',
      updatedAt: ago(17),
      readMinutes: 4,
      keywords: ['stranger', 'grooming', 'fake profile', 'secret', 'online friend'],
      text: {
        'en': const ItemText(
          title: 'Online strangers and grooming signs',
          summary: 'Not everyone online is who they say. These signs help you spot when a "friend" is a risk.',
          sections: [
            ContentSection('Warning signs', tone: SectionTone.caution, bullets: [
              'They give lots of compliments and gifts, like game currency.',
              'They ask you to keep your chats secret.',
              'They want to move to a private or disappearing-message app.',
              'They ask for photos, or to meet in person.',
            ]),
            ContentSection('What to do', tone: SectionTone.action, bullets: [
              'Stop replying, and don\'t send anything.',
              'Save the chat and block the account.',
              'Tell a trusted adult. You won\'t be in trouble.',
              'In danger? Call 112. Children can also call Childline on 1098.',
            ]),
          ],
        ),
      },
    ),
    ContentItem(
      id: 'ar_fake_jobs',
      type: ContentType.article,
      categoryId: 'jobs',
      updatedAt: ago(19),
      readMinutes: 4,
      requiresLogin: true,
      keywords: ['job', 'internship', 'offer letter', 'registration fee', 'hr'],
      text: {
        'en': const ItemText(
          title: 'Spotting fake job and internship offers',
          summary: 'Real employers don\'t charge you. Here\'s how to check any offer in five minutes.',
          sections: [
            ContentSection('Red flags', tone: SectionTone.caution, bullets: [
              'A fee for registration, training, laptop or "security deposit".',
              'An offer without an interview.',
              'An email from a free address (gmail, yahoo) for a big company.',
            ]),
            ContentSection('How to check', tone: SectionTone.action, bullets: [
              'Find the job on the company\'s official careers page.',
              'Call the company on a number from its official website.',
              'Search the recruiter\'s name with the word "scam".',
            ]),
          ],
        ),
      },
    ),

    // ───────────────────────────── Action guides ("What do I do now?") ─────────────────────────────
    ContentItem(
      id: 'g_money',
      type: ContentType.guide,
      categoryId: 'banking',
      severity: Severity.urgent,
      updatedAt: ago(1),
      keywords: ['lost money', 'payment scam', 'fraud', 'upi fraud', 'money taken', 'debited', 'sent money'],
      text: {
        'en': _guide(
          title: 'Money was taken or I paid a scammer',
          summary: 'Act fast. The first hours matter most for stopping the money.',
          now: [
            'Call 1930, the National Cyber Crime Helpline, right away.',
            'Call your bank using the number on your card or in the official app. Ask them to block your card, UPI and net banking.',
            'Don\'t send any more money, even if the scammer promises a refund.',
          ],
          dont: [
            'Don\'t trust "recovery agents" who offer to get your money back for a fee. That\'s a second scam.',
            'Don\'t delete chats or messages.',
          ],
          evidence: [
            'Transaction IDs (UTR numbers), amounts, dates and times.',
            'The scammer\'s phone number, UPI ID or bank account.',
            'Screenshots of chats, websites and payment screens.',
            'Your bank statement showing the transaction.',
          ],
          secure: [
            'Change your banking and UPI PINs and passwords.',
            'Uninstall any app the scammer asked you to install.',
          ],
          report:
              'Call 1930 and file a complaint at cybercrime.gov.in under financial fraud. Note your complaint number and keep it safe.',
        ),
      },
    ),
    ContentItem(
      id: 'g_otp',
      type: ContentType.guide,
      categoryId: 'banking',
      severity: Severity.urgent,
      updatedAt: ago(1),
      keywords: [
        'shared otp',
        'gave otp',
        'told otp',
        'shared details',
        'shared pin',
        'shared password',
        'card details'
      ],
      text: {
        'en': _guide(
          title: 'I shared my OTP or bank details',
          summary: 'Stay calm and act now. You may be able to stop anything from happening.',
          now: [
            'Call your bank on its official number. Ask them to block your card and pause online transactions.',
            'Change your net banking password and UPI PIN from the official app.',
            'If any money has already left your account, call 1930.',
          ],
          dont: [
            'Don\'t share any more codes, even if the caller says it\'s to "cancel" the first one.',
          ],
          evidence: [
            'The number that called or messaged you.',
            'The OTP message you received (don\'t delete it).',
          ],
          secure: [
            'Turn on transaction alerts by SMS and email.',
            'Check for new payees or linked devices in your banking app.',
          ],
          report:
              'Report the call or message on Sanchar Saathi (Chakshu). If money was taken, call 1930 and file at cybercrime.gov.in.',
        ),
      },
    ),
    ContentItem(
      id: 'g_link',
      type: ContentType.guide,
      categoryId: 'phishing',
      severity: Severity.important,
      updatedAt: ago(2),
      keywords: ['clicked link', 'opened link', 'suspicious link', 'phishing', 'downloaded', 'apk'],
      text: {
        'en': _guide(
          title: 'I clicked a suspicious link',
          summary: 'Clicking alone is often harmless. What matters is what you entered or installed.',
          now: [
            'Close the page. Don\'t enter anything else.',
            'If you typed a password, change it now on the official app or site.',
            'If you entered card or bank details, call your bank to block your card.',
            'If an app was installed, uninstall it and restart your phone.',
          ],
          evidence: [
            'The message containing the link (screenshot it).',
            'The full web address, if you can copy it.',
          ],
          secure: [
            'Turn on 2-step verification for email and social media.',
            'Update your phone\'s software.',
          ],
          report: 'Report the message on Sanchar Saathi (Chakshu). If money was lost, call 1930.',
        ),
      },
    ),
    ContentItem(
      id: 'g_hacked',
      type: ContentType.guide,
      categoryId: 'accounts',
      severity: Severity.important,
      updatedAt: ago(2),
      keywords: [
        'hacked',
        'account hacked',
        'can\'t log in',
        'password changed',
        'instagram hacked',
        'whatsapp hacked'
      ],
      text: {
        'en': _guide(
          title: 'My account was hacked',
          summary: 'You can usually get it back. Start with the app\'s official recovery page.',
          now: [
            'Try to log in and reset your password from the official app.',
            'If you can\'t, use the app\'s "hacked account" help page. Search inside the app, not on Google.',
            'Warn friends and family that messages from your account may be fake.',
          ],
          dont: [
            'Don\'t pay anyone who claims they can "hack it back".',
          ],
          evidence: [
            'Screenshots of security emails ("your password was changed").',
            'Any messages the hacker sent from your account.',
          ],
          secure: [
            'Once you\'re back in, turn on 2-step verification.',
            'Sign out of all other devices.',
            'Change the password on your email account too.',
          ],
          report:
              'If someone is misusing your account to cheat others or threaten you, file a complaint at cybercrime.gov.in.',
        ),
      },
    ),
    ContentItem(
      id: 'g_bullying',
      type: ContentType.guide,
      categoryId: 'bullying',
      severity: Severity.important,
      updatedAt: ago(3),
      keywords: ['bullied', 'bullying', 'harassed', 'troll', 'mean messages', 'humiliated'],
      text: {
        'en': _guide(
          title: "I'm being bullied or harassed",
          summary: "It's not your fault, and you don't have to deal with it alone.",
          now: [
            'Don\'t reply, even if you want to.',
            'Take screenshots of messages, posts and profiles.',
            'Block and report the account in the app.',
            'Tell someone you trust: a parent, teacher, counsellor or friend.',
          ],
          evidence: [
            'Screenshots that show the username, date and time.',
            'Links to posts or profiles.',
          ],
          contact: [
            'A trusted adult or school counsellor.',
            'Childline 1098, if you\'re under 18.',
            'Tele-MANAS 14416, if you\'re feeling overwhelmed.',
          ],
          report:
              'Report it in the app first. If it includes threats, sexual content or keeps happening, file a complaint at cybercrime.gov.in. There\'s a dedicated section for women and children.',
        ),
      },
    ),
    ContentItem(
      id: 'g_suspicious',
      type: ContentType.guide,
      categoryId: 'phishing',
      severity: Severity.info,
      updatedAt: ago(3),
      keywords: ['suspicious message', 'is this a scam', 'strange call', 'sms', 'whatsapp message', 'email'],
      text: {
        'en': _guide(
          title: 'I got a suspicious message or call',
          summary: 'Good instinct. Pausing is the best thing you can do. Here\'s how to check.',
          now: [
            'Don\'t tap links, call back numbers in the message, or share any codes.',
            'Ask: is it pushing me to act right now? Is it asking for money, OTP or details?',
            'Check by opening the official app or calling the official number yourself.',
          ],
          dont: [
            'Don\'t forward it to friends "just to check". Send a screenshot instead.',
          ],
          report: 'Report suspected fraud calls and messages on Sanchar Saathi (Chakshu), then delete or block.',
        ),
      },
    ),
    ContentItem(
      id: 'g_fake_profile',
      type: ContentType.guide,
      categoryId: 'strangers',
      severity: Severity.info,
      updatedAt: ago(4),
      keywords: ['fake profile', 'impersonating me', 'using my photos', 'fake account'],
      text: {
        'en': _guide(
          title: 'Someone made a fake profile of me',
          summary: 'Platforms take impersonation seriously. Reporting it usually gets it removed.',
          now: [
            'Screenshot the profile, including the username and link.',
            'Report it as "impersonation" in the app. Ask friends to report it too.',
            'Post on your real account that the other one is fake.',
          ],
          evidence: [
            'Profile link and screenshots.',
            'Any messages it sent to others.',
          ],
          report: 'If it\'s used to harass, threaten or cheat people, file a complaint at cybercrime.gov.in.',
        ),
      },
    ),
    ContentItem(
      id: 'g_threat',
      type: ContentType.guide,
      categoryId: 'bullying',
      severity: Severity.urgent,
      updatedAt: ago(1),
      keywords: [
        'blackmail',
        'sextortion',
        'threat',
        'leak photos',
        'private photos',
        'video call recorded',
        'morphed photos'
      ],
      text: {
        'en': _guide(
          title: "Someone is threatening or blackmailing me",
          summary: 'This is a crime, and it is not your fault. Help is available, and you are not alone.',
          now: [
            'Stop replying. Don\'t pay. Paying almost always leads to more demands.',
            'Don\'t delete the chat. Save screenshots of everything.',
            'Tell someone you trust today.',
            'If you are in immediate danger, call 112.',
          ],
          evidence: [
            'Screenshots of the threats, the account and the username.',
            'Any payment details they asked you to use.',
          ],
          contact: [
            'Childline 1098, if you\'re under 18.',
            'Women Helpline 181.',
            'Tele-MANAS 14416, for free, private support.',
            'Adults can use StopNCII.org to help stop intimate images being shared on major platforms.',
          ],
          report:
              'File a complaint at cybercrime.gov.in. Use the section for crimes against women and children where it applies.',
        ),
      },
    ),
    ContentItem(
      id: 'g_deepfake',
      type: ContentType.guide,
      categoryId: 'ai',
      severity: Severity.important,
      updatedAt: ago(4),
      keywords: ['deepfake', 'fake video of me', 'morphed', 'ai photo', 'voice clone'],
      text: {
        'en': _guide(
          title: 'A deepfake of me is being shared',
          summary: 'You can get it taken down. Act quickly and save proof first.',
          now: [
            'Save links and screenshots before reporting. Posts can disappear.',
            'Report it to the platform as fake, non-consensual or impersonation content.',
            'Tell people close to you that it is fake.',
          ],
          dont: [
            'Don\'t engage with or pay anyone using it to threaten you.',
          ],
          evidence: [
            'Links to every post you find.',
            'Screenshots that show the account and the date.',
          ],
          report: 'File a complaint at cybercrime.gov.in. If you\'re being threatened, also see the blackmail guide.',
        ),
      },
    ),
  ];
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/content_repository.dart';
import 'models/content.dart';
import 'screens/auth_screens.dart';
import 'screens/chatbot_screen.dart';
import 'screens/content_detail_screen.dart';
import 'screens/expert_screens.dart';
import 'screens/help_screens.dart';
import 'screens/info_screens.dart';
import 'screens/profile_screens.dart';
import 'screens/search_screen.dart';
import 'screens/short_player_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';
import 'widgets/common.dart';

/// Every route in the app goes through here, so login walls and
/// "content no longer available" handling live in one place.
class Nav {
  Nav._();

  static Future<T?> push<T>(BuildContext context, Widget page) =>
      Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

  static void openItem(BuildContext context, ContentItem item) {
    if (item.type == ContentType.short) {
      push(context, ShortPlayerScreen(itemId: item.id));
      return;
    }
    if (item.requiresLogin && !context.read<AppState>().isSignedIn) {
      showLoginPrompt(
        context,
        title: 'Sign in to read the full guide',
        message: 'Deep-dive articles are for registered users. Alerts, tips and help guides stay free for everyone.',
      );
      return;
    }
    push(context, ContentDetailScreen(itemId: item.id));
  }

  static void openById(BuildContext context, String id) {
    final item = context.read<ContentRepository>().byId(id);
    if (item == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("That content isn't available right now.")),
      );
      return;
    }
    openItem(context, item);
  }

  static void openReport(BuildContext context, {String? kind}) => push(context, ReportGuideScreen(initialKind: kind));
  static void openChat(BuildContext context, {String? query}) => push(context, ChatbotScreen(initialQuery: query));
  static void openSearch(BuildContext context, {String? query}) => push(context, SearchScreen(initialQuery: query));
  static void openTopic(BuildContext context, String topicId) => push(context, TopicScreen(topicId: topicId));
  static void openAlerts(BuildContext context) => push(context, const AlertsListScreen());
  static void openWhatHappened(BuildContext context) => push(context, const WhatHappenedScreen());
  static void openProfile(BuildContext context) => push(context, const ProfileScreen());
  static void openSignIn(BuildContext context) => push(context, const PhoneScreen(fromApp: true));

  static void openExpert(BuildContext context) {
    if (!context.read<AppState>().isSignedIn) {
      showLoginPrompt(
        context,
        title: 'Sign in to ask an expert',
        message: 'So an expert can reply to you, register with your name and mobile number. No email or photo.',
      );
      return;
    }
    push(context, const ExpertRequestScreen());
  }

  static void openMyRequests(BuildContext context) => push(context, const MyRequestsScreen());
}

/// Shown when a guest taps a registered-only feature.
Future<void> showLoginPrompt(BuildContext context, {required String title, required String message}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheet) {
      final cp = sheet.cp;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CpSpace.xxl, 0, CpSpace.xxl, CpSpace.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBubble(Icons.lock_outline, background: cp.sparkSoft, foreground: cp.sparkText),
              const SizedBox(height: CpSpace.l),
              Text(title, style: sheet.text.headlineSmall),
              const SizedBox(height: CpSpace.s),
              Text(message, style: sheet.text.bodyMedium),
              const SizedBox(height: CpSpace.xl),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.of(sheet).pop();
                    Nav.openSignIn(context);
                  },
                  child: const Text('Sign in with mobile number'),
                ),
              ),
              const SizedBox(height: CpSpace.s),
              SizedBox(
                width: double.infinity,
                child: TextButton(onPressed: () => Navigator.of(sheet).pop(), child: const Text('Maybe later')),
              ),
            ],
          ),
        ),
      );
    },
  );
}

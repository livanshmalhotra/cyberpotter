import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/content_repository.dart';
import 'data/seed_content.dart';
import 'services/api_client.dart';
import 'services/api_institute_search.dart';
import 'services/backend_sync.dart';
import 'services/chatbot_service.dart';
import 'services/institute_search.dart';
import 'services/otp_gateway.dart';
import 'services/search_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = await AppState.load();
  final repository = LocalContentRepository(buildSeedContent(DateTime.now()));

  // With --dart-define=API_BASE_URL=... sign-in, institute search and the
  // profile use the Cyber Potter server. Without it, the demo stand-ins.
  final api = apiBaseUrl.isEmpty ? null : ApiClient(apiBaseUrl);
  final sync = api == null ? null : BackendSync(api, appState);
  sync?.registerDevice();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: appState),
        ChangeNotifierProvider<ContentRepository>.value(value: repository),
        Provider<OtpGateway>(create: (_) => api == null ? DemoOtpGateway() : ApiOtpGateway(api)),
        Provider<BackendSync?>.value(value: sync),
        Provider<SearchService>(create: (_) => const SearchService()),
        Provider<ChatbotService>(create: (_) => ChatbotService()),
        Provider<InstituteSearch>(
          create: (_) => api == null ? const DemoInstituteSearch() : ApiInstituteSearch(api),
        ),
      ],
      child: const CyberPotterApp(),
    ),
  );
}

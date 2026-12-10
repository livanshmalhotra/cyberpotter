// Writes the app's launch content as JSON for the server's first database load:
//   dart run tool/export_seed.dart > backend/prisma/seed/content.json
// The server loads it once, when its content table is empty (npm run dev or
// npm run db:seed). After that, staff edit content in the admin panel.
import 'dart:convert';
import 'dart:io';

import 'package:cyber_potter/data/seed_content.dart';

void main() {
  final items = buildSeedContent(DateTime.now());
  stdout.write(const JsonEncoder.withIndent('  ').convert([for (final i in items) i.toJson()]));
  stdout.writeln();
}

import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/main.dart' show MyApp;

import '../test/support/test_backend.dart';

/// The QA build starts signed in and has no connection to the live project.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final backend = TestBackend();
  await backend.initialize();
  await backend.signIn();
  runApp(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: Banner(
        message: 'OFFLINE QA',
        location: BannerLocation.topStart,
        child: MyApp(),
      ),
    ),
  );
}

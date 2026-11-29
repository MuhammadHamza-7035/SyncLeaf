import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/record_provider.dart';
import 'providers/template_provider.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class SyncLeafApp extends StatefulWidget {
  const SyncLeafApp({super.key, required this.authProvider});

  final AuthProvider authProvider;

  @override
  State<SyncLeafApp> createState() => _SyncLeafAppState();
}

class _SyncLeafAppState extends State<SyncLeafApp> {
  late final GoRouter _router = createAppRouter(widget.authProvider);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: widget.authProvider),
        ChangeNotifierProxyProvider<AuthProvider, TemplateProvider>(
          create: (_) => TemplateProvider(),
          update: (_, auth, templates) {
            final provider = templates ?? TemplateProvider();
            provider.setActiveOwner(auth.user?.uid);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, RecordProvider>(
          create: (_) => RecordProvider(),
          update: (_, auth, records) {
            final provider = records ?? RecordProvider();
            provider.setActiveOwner(auth.user?.uid);
            return provider;
          },
        ),
      ],
      child: MaterialApp.router(
        title: 'SyncLeaf',
        theme: AppTheme.light,
        routerConfig: _router,
      ),
    );
  }
}

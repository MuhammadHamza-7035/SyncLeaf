import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/record_provider.dart';
import 'providers/sync_provider.dart';
import 'providers/template_provider.dart';
import 'router/app_router.dart';
import 'services/app_lock_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_lock_gate.dart';

class SyncLeafApp extends StatefulWidget {
  const SyncLeafApp({
    super.key,
    required this.authProvider,
    required this.appLockService,
  });

  final AuthProvider authProvider;
  final AppLockService appLockService;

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
    return AppLockGate(
      appLockService: widget.appLockService,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(
            value: widget.authProvider,
          ),
          ChangeNotifierProxyProvider<AuthProvider, SyncProvider>(
            create: (_) => SyncProvider(),
            update: (_, auth, sync) {
              final provider = sync ?? SyncProvider();
              unawaited(provider.setActiveOwner(auth.user?.uid));
              return provider;
            },
          ),
          ChangeNotifierProxyProvider2<
            AuthProvider,
            SyncProvider,
            TemplateProvider
          >(
            create: (_) => TemplateProvider(),
            update: (_, auth, sync, templates) {
              final provider = templates ?? TemplateProvider();
              provider.setActiveOwner(auth.user?.uid);
              provider.setLocalDataChangedCallback(sync.localDataChanged);
              provider.applyRestoreGeneration(sync.restoreGeneration);
              return provider;
            },
          ),
          ChangeNotifierProxyProvider2<
            AuthProvider,
            SyncProvider,
            RecordProvider
          >(
            create: (_) => RecordProvider(),
            update: (_, auth, sync, records) {
              final provider = records ?? RecordProvider();
              provider.setActiveOwner(auth.user?.uid);
              provider.setLocalDataChangedCallback(sync.localDataChanged);
              provider.applyRestoreGeneration(sync.restoreGeneration);
              return provider;
            },
          ),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          title: 'SyncLeaf',
          theme: AppTheme.light,
          routerConfig: _router,
        ),
      ),
    );
  }
}

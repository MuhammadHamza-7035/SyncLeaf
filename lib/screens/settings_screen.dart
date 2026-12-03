import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/repositories/record_repository.dart';
import '../data/repositories/template_repository.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';
import '../services/app_lock_service.dart';
import '../theme/app_colors.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppLockService _appLockService = AppLockService();
  bool _appLock = false;
  bool _appLockLoaded = false;
  bool _appLockSaving = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAppLock());
  }

  Future<void> _loadAppLock() async {
    try {
      final enabled = await _appLockService.isEnabled();
      if (!mounted) return;
      setState(() {
        _appLock = enabled;
        _appLockLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _appLockLoaded = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not read app lock setting. $error')),
      );
    }
  }

  Future<void> _setAppLock(bool enabled) async {
    if (_appLockSaving) return;
    if (enabled) {
      final supported = await _appLockService.isDeviceSupported();
      if (!mounted) return;
      if (!supported) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Screen lock required'),
            content: const Text(
              'App lock needs a screen lock on this device. Set a PIN, '
              'pattern, password, or biometric in system settings, then try '
              'again.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }
    }

    setState(() => _appLockSaving = true);
    try {
      await _appLockService.setEnabled(enabled);
      if (!mounted) return;
      setState(() => _appLock = enabled);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update app lock. $error')),
      );
    } finally {
      if (mounted) setState(() => _appLockSaving = false);
    }
  }

  Future<void> _signOut() async {
    final pendingCount =
        await TemplateRepository().pendingCount() +
        await RecordRepository().pendingCount();
    if (!mounted) return;

    if (pendingCount > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pending uploads'),
          content: Text(
            '$pendingCount upload${pendingCount == 1 ? '' : 's'} are waiting. '
            'Signing out keeps all local data on this device. Continue?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Stay signed in'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign out'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _signingOut = true);
    try {
      await context.read<AuthProvider>().signOut();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not sign out. $error')));
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _restoreFromCloud() async {
    final sync = context.read<SyncProvider>();
    if (!sync.isOnline || sync.syncing || sync.restoring) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore from cloud?'),
        content: const Text(
          'This downloads your cloud templates and records to this device. '
          'Local unsynced changes are kept and will not be overwritten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await sync.restoreNow();
    if (!mounted) return;
    final message = sync.message;
    if (message == null) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final sync = context.watch<SyncProvider>();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Settings',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tealSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'v1.0',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.tealDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _GroupTitle(title: 'Account'),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(18),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auth.name == null || auth.name!.isEmpty
                              ? 'Field collector'
                              : auth.name!,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          auth.email ?? 'No email address',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.line),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _signingOut
                            ? null
                            : () => unawaited(_signOut()),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: Color(0xFFE6B8B8)),
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _signingOut ? 'Signing out...' : 'Sign out',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _GroupTitle(title: 'Sync'),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(18),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _SwitchRow(
                    title: 'Retry automatically when online',
                    subtitle: 'Uploads queued records on reconnect',
                    value: sync.retryAutomatically,
                    onChanged: (value) => unawaited(
                      context.read<SyncProvider>().setRetryAutomatically(value),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.line),
                  _RestoreRow(
                    enabled: sync.isOnline && !sync.syncing && !sync.restoring,
                    subtitle: sync.isOnline
                        ? 'Download your cloud templates and records'
                        : 'Connect to restore your cloud data',
                    onTap: () => unawaited(_restoreFromCloud()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _GroupTitle(title: 'Data security'),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(18),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _SwitchRow(
                    title: 'App lock',
                    subtitle: _appLockLoaded
                        ? 'Require screen lock or biometrics on launch'
                        : 'Checking device security...',
                    value: _appLock,
                    onChanged: _appLockLoaded && !_appLockSaving
                        ? (value) => unawaited(_setAppLock(value))
                        : null,
                  ),
                  const Divider(height: 1, color: AppColors.line),
                  const _AlwaysOnRow(
                    title: 'Encrypt data on this device',
                    subtitle: 'SQLCipher AES-256 encryption for local data',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 7),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.muted,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _RestoreRow extends StatelessWidget {
  const _RestoreRow({
    required this.enabled,
    required this.subtitle,
    required this.onTap,
  });

  final bool enabled;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.cloud_download_outlined,
                size: 22,
                color: enabled ? AppColors.tealDark : AppColors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Restore from cloud',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: enabled ? AppColors.ink : AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: enabled ? AppColors.muted : AppColors.line,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlwaysOnRow extends StatelessWidget {
  const _AlwaysOnRow({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.tealSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Always on',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.tealDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

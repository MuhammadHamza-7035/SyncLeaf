import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/leaf_icon.dart';

/// Static cold-start splash. Shown only while the app is starting.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.error, this.onRetry});

  static const Color _lime = Color(0xFFB8ED75);
  static const Color _tile = Color(0xFF174843);
  static const Color _gradientStart = Color(0xFF186862);
  static const Color _gradientMiddle = Color(0xFF165D58);
  static const Color _gradientEnd = Color(0xFF144B48);

  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: _gradientEnd,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _gradientMiddle,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_gradientStart, _gradientMiddle, _gradientEnd],
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _BrandMark(),
                const SizedBox(height: 16),
                const _Wordmark(),
                if (hasError) ...[
                  const SizedBox(height: 28),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        height: 1.45,
                        color: Color(0xCCFFFFFF),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: onRetry,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _lime,
                      side: BorderSide(color: _lime.withValues(alpha: 0.45)),
                      minimumSize: const Size(132, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 106,
      height: 106,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: SplashScreen._lime.withValues(alpha: 0.10),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: SplashScreen._lime.withValues(alpha: 0.10),
            blurRadius: 40,
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: SplashScreen._tile,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: SplashScreen._lime.withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: const Center(child: LeafIcon(size: 44)),
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return const Text.rich(
      TextSpan(
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
          height: 1.1,
          color: Colors.white,
        ),
        children: [
          TextSpan(text: 'Sync'),
          TextSpan(
            text: 'Leaf',
            style: TextStyle(color: SplashScreen._lime),
          ),
        ],
      ),
    );
  }
}

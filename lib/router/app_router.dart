import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../screens/export_summary_screen.dart';
import '../screens/form_builder_screen.dart';
import '../screens/new_record_screen.dart';
import '../screens/preview_screen.dart';
import '../screens/record_detail_screen.dart';
import '../screens/records_screen.dart';
import '../screens/register_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/sign_in_screen.dart';
import '../screens/sync_status_screen.dart';
import '../screens/team_screen.dart';
import '../screens/templates_screen.dart';
import '../widgets/main_shell.dart';

GoRouter createAppRouter(AuthProvider authProvider) => GoRouter(
  initialLocation: '/sign-in',
  refreshListenable: authProvider,
  redirect: (context, state) {
    if (authProvider.isInitializing) return null;
    final isAuthRoute =
        state.matchedLocation == '/sign-in' ||
        state.matchedLocation == '/register';
    if (!authProvider.signedIn) return isAuthRoute ? null : '/sign-in';
    return isAuthRoute ? '/templates' : null;
  },
  routes: [
    GoRoute(
      path: '/sign-in',
      builder: (context, state) => const SignInScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => MainShell(
        navigationShell: navigationShell,
        currentLocation: state.uri.path,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/templates',
              builder: (context, state) => const TemplatesScreen(),
              routes: [
                GoRoute(
                  path: 'new',
                  builder: (context, state) => const FormBuilderScreen(),
                ),
                GoRoute(
                  path: ':templateId/edit',
                  builder: (context, state) => FormBuilderScreen(
                    templateId: state.pathParameters['templateId'],
                  ),
                ),
                GoRoute(
                  path: ':templateId/preview',
                  builder: (context, state) => PreviewScreen(
                    templateId: state.pathParameters['templateId']!,
                  ),
                ),
                GoRoute(
                  path: ':templateId/summary',
                  builder: (context, state) => ExportSummaryScreen(
                    templateId: state.pathParameters['templateId']!,
                  ),
                ),
                GoRoute(
                  path: ':templateId/team',
                  builder: (context, state) => TeamScreen(
                    templateId: state.pathParameters['templateId']!,
                  ),
                ),
                GoRoute(
                  path: ':templateId/records',
                  builder: (context, state) => RecordsScreen(
                    templateId: state.pathParameters['templateId']!,
                  ),
                  routes: [
                    GoRoute(
                      path: 'new',
                      builder: (context, state) => NewRecordScreen(
                        templateId: state.pathParameters['templateId']!,
                      ),
                    ),
                    GoRoute(
                      path: ':recordId/edit',
                      builder: (context, state) => NewRecordScreen(
                        templateId: state.pathParameters['templateId']!,
                        recordId: state.pathParameters['recordId'],
                      ),
                    ),
                    GoRoute(
                      path: ':recordId',
                      builder: (context, state) => RecordDetailScreen(
                        templateId: state.pathParameters['templateId']!,
                        recordId: state.pathParameters['recordId']!,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/sync',
              builder: (context, state) => const SyncStatusScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

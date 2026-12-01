import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/theme.dart';
import 'providers/app_state_provider.dart';
import 'providers/auth_provider.dart';
import 'screens/appointments_screen.dart';
import 'screens/assistant_screen.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/documents_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/queue_screen.dart';
import 'screens/readiness_screen.dart';
import 'screens/services_screen.dart';
import 'widgets/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final apiClient = ApiClient();
  runApp(CivicEaseApp(apiClient: apiClient));
}

class CivicEaseApp extends StatelessWidget {
  final ApiClient apiClient;

  const CivicEaseApp({super.key, required this.apiClient});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(api: apiClient)..init(),
        ),
        ChangeNotifierProvider(
          create: (_) => AppStateProvider(api: apiClient),
        ),
      ],
      child: MaterialApp(
        title: 'CivicEase – Sri Lankan Citizen Service Preparation Platform',
        debugShowCheckedModeBanner: false,
        theme: CivicTheme.buildTheme(),
        home: const _CivicEaseRootGate(),
      ),
    );
  }
}

class _CivicEaseRootGate extends StatefulWidget {
  const _CivicEaseRootGate();

  @override
  State<_CivicEaseRootGate> createState() => _CivicEaseRootGateState();
}

class _CivicEaseRootGateState extends State<_CivicEaseRootGate> {
  int? _bootstrappedUserId;

  Widget _buildActiveScreen(NavSection section) {
    switch (section) {
      case NavSection.dashboard:
        return const DashboardScreen();
      case NavSection.services:
        return const ServicesScreen();
      case NavSection.assistant:
        return const AssistantScreen();
      case NavSection.documents:
        return const DocumentsScreen();
      case NavSection.readiness:
        return const ReadinessScreen();
      case NavSection.appointments:
        return const AppointmentsScreen();
      case NavSection.queue:
        return const QueueScreen();
      case NavSection.notifications:
        return const NotificationsScreen();
      case NavSection.profile:
        return const ProfileScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final state = context.watch<AppStateProvider>();

    if (!auth.initialized) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: CivicTheme.accentTeal),
              SizedBox(height: 16),
              Text(
                'Loading CivicEase...',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: CivicTheme.primaryBlue,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!auth.isAuthenticated) {
      _bootstrappedUserId = null;
      return const AuthScreen();
    }

    final currentUser = auth.user!;
    if (_bootstrappedUserId != currentUser.id) {
      _bootstrappedUserId = currentUser.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<AppStateProvider>().bootstrapAfterLogin(
                preferredLanguage: currentUser.preferredLanguage,
                browserNotifsEnabled: currentUser.browserNotificationsEnabled,
              );
        }
      });
    }

    return CivicAppShell(
      onOpenVerifyEmail: () => showEmailVerificationDialog(context),
      child: _buildActiveScreen(state.currentSection),
    );
  }
}

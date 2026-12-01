import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../providers/app_state_provider.dart';
import '../providers/auth_provider.dart';

class _NavItemSpec {
  final NavSection section;
  final String label;
  final IconData icon;

  const _NavItemSpec(this.section, this.label, this.icon);
}

const List<_NavItemSpec> _navItems = [
  _NavItemSpec(NavSection.dashboard, 'Dashboard', Icons.dashboard_rounded),
  _NavItemSpec(NavSection.services, 'Government Services', Icons.account_balance_rounded),
  _NavItemSpec(NavSection.assistant, 'AI Service Assistant', Icons.auto_awesome_rounded),
  _NavItemSpec(NavSection.documents, 'My Documents', Icons.document_scanner_rounded),
  _NavItemSpec(NavSection.readiness, 'Visit Readiness', Icons.fact_check_rounded),
  _NavItemSpec(NavSection.appointments, 'Appointments', Icons.calendar_month_rounded),
  _NavItemSpec(NavSection.queue, 'Queue Tracking', Icons.confirmation_number_rounded),
  _NavItemSpec(NavSection.notifications, 'Notifications', Icons.notifications_active_rounded),
  _NavItemSpec(NavSection.profile, 'My Profile', Icons.person_rounded),
];

class CivicAppShell extends StatelessWidget {
  final Widget child;
  final VoidCallback onOpenVerifyEmail;

  const CivicAppShell({
    super.key,
    required this.child,
    required this.onOpenVerifyEmail,
  });

  Future<void> _handleLogout(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final state = context.read<AppStateProvider>();
    await auth.logout();
    state.resetOnLogout();
  }

  Widget _buildSidebarContent(BuildContext context, {bool inDrawer = false}) {
    final appState = context.watch<AppStateProvider>();
    final auth = context.watch<AuthProvider>();
    final unread = appState.unreadNotificationsCount;

    return Container(
      width: 268,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [CivicTheme.primaryBlue, Color(0xFF0A2A4D)],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: CivicTheme.lightTeal,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CivicEase',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          'Sri Lanka Citizen Hub',
                          style: TextStyle(
                            color: Color(0xFFA7D8DE),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Color(0x28FFFFFF), height: 1),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final item in _navItems)
                    _SidebarTile(
                      label: item.label,
                      icon: item.icon,
                      selected: appState.currentSection == item.section,
                      badgeCount: item.section == NavSection.notifications ? unread : 0,
                      onTap: () {
                        appState.navigateTo(item.section);
                        if (inDrawer) Navigator.of(context).pop();
                      },
                    ),
                ],
              ),
            ),
            const Divider(color: Color(0x28FFFFFF), height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  if (auth.user != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: CivicTheme.accentTeal,
                            child: Text(
                              auth.user!.fullName.isNotEmpty
                                  ? auth.user!.fullName[0].toUpperCase()
                                  : 'C',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  auth.user!.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  auth.user!.district ?? 'Sri Lanka',
                                  style: const TextStyle(
                                    color: Color(0xFFB7D3EC),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  _SidebarTile(
                    label: 'Logout',
                    icon: Icons.logout_rounded,
                    selected: false,
                    isDanger: true,
                    onTap: () async {
                      if (inDrawer) Navigator.of(context).pop();
                      await _handleLogout(context);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 1024;
    final appState = context.watch<AppStateProvider>();
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    return Scaffold(
      drawer: isDesktop ? null : Drawer(child: _buildSidebarContent(context, inDrawer: true)),
      body: Row(
        children: [
          if (isDesktop) _buildSidebarContent(context),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 66,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: const BoxDecoration(
                    color: CivicTheme.cardWhite,
                    border: Border(bottom: BorderSide(color: CivicTheme.borderColor)),
                  ),
                  child: Row(
                    children: [
                      if (!isDesktop)
                        Builder(
                          builder: (ctx) => IconButton(
                            icon: const Icon(Icons.menu_rounded),
                            tooltip: 'Open navigation menu',
                            onPressed: () => Scaffold.of(ctx).openDrawer(),
                          ),
                        ),
                      if (!isDesktop) const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: CivicTheme.softTealBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_user_outlined,
                                size: 15, color: CivicTheme.accentTeal),
                            SizedBox(width: 6),
                            Text(
                              'Independent Citizen Platform • Simulated Data',
                              style: TextStyle(
                                color: CivicTheme.accentTeal,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (user != null && !user.emailVerified)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: TextButton.icon(
                            onPressed: onOpenVerifyEmail,
                            icon: const Icon(Icons.mark_email_unread_outlined,
                                size: 17, color: CivicTheme.statusWarning),
                            label: const Text(
                              'Verify Email',
                              style: TextStyle(
                                color: CivicTheme.statusWarning,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      // Language switcher (EN / සිංහල / தமிழ்)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: CivicTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: CivicTheme.borderColor),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: appState.language,
                            isDense: true,
                            icon: const Icon(Icons.translate_rounded, size: 16),
                            items: AppConstants.languageLabels.entries
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e.key,
                                    child: Text(
                                      e.value,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                appState.setLanguage(val);
                                auth.updateProfile(preferredLanguage: val);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Notifications',
                        onPressed: () =>
                            appState.navigateTo(NavSection.notifications),
                        icon: Badge(
                          isLabelVisible: appState.unreadNotificationsCount > 0,
                          label: Text('${appState.unreadNotificationsCount}'),
                          backgroundColor: CivicTheme.statusDanger,
                          child: const Icon(Icons.notifications_none_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1320),
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final int badgeCount;
  final bool isDanger;
  final VoidCallback onTap;

  const _SidebarTile({
    required this.label,
    required this.icon,
    required this.selected,
    this.badgeCount = 0,
    this.isDanger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = selected
        ? CivicTheme.accentTeal
        : (isDanger ? Colors.red.withValues(alpha: 0.14) : Colors.transparent);
    final fgColor = selected
        ? Colors.white
        : (isDanger ? const Color(0xFFFCA5A5) : const Color(0xFFD6E6F5));

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Icon(icon, size: 20, color: fgColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: CivicTheme.statusDanger,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

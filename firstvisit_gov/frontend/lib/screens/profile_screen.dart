import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../providers/app_state_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/disclaimer_banner.dart';
import 'auth/auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _curPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _delEmailCtrl = TextEditingController();
  final _delReasonCtrl = TextEditingController();

  String _district = 'Colombo';
  String _language = 'en';
  bool _browserNotifs = true;
  bool _initialized = false;
  bool _savingProfile = false;
  bool _savingPassword = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _curPassCtrl.dispose();
    _newPassCtrl.dispose();
    _delEmailCtrl.dispose();
    _delReasonCtrl.dispose();
    super.dispose();
  }

  void _syncUser(AuthProvider auth) {
    final user = auth.user;
    if (_initialized || user == null) return;
    _initialized = true;
    _nameCtrl.text = user.fullName;
    _phoneCtrl.text = user.phone ?? '';
    _district = AppConstants.sriLankaDistricts.contains(user.district)
        ? user.district!
        : 'Colombo';
    _language = user.preferredLanguage;
    _browserNotifs = user.browserNotificationsEnabled;
  }

  Future<void> _saveProfile() async {
    setState(() => _savingProfile = true);
    try {
      final auth = context.read<AuthProvider>();
      final state = context.read<AppStateProvider>();
      final ok = await auth.updateProfile(
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        district: _district,
        preferredLanguage: _language,
        browserNotificationsEnabled: _browserNotifs,
      );
      if (ok && mounted) {
        state.setLanguage(_language);
        state.setBrowserNotificationsEnabled(_browserNotifs);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile settings saved.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    if (_curPassCtrl.text.isEmpty || _newPassCtrl.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter current password and a new password (min 8 chars).')),
      );
      return;
    }
    setState(() => _savingPassword = true);
    try {
      final msg = await context
          .read<AuthProvider>()
          .changePassword(_curPassCtrl.text, _newPassCtrl.text);
      _curPassCtrl.clear();
      _newPassCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  Future<void> _requestDeletion({required bool immediate}) async {
    if (_delEmailCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Type your email address to confirm.')),
      );
      return;
    }
    try {
      final auth = context.read<AuthProvider>();
      final state = context.read<AppStateProvider>();
      final res = await auth.requestAccountDeletion(
        confirmEmail: _delEmailCtrl.text.trim(),
        reason: _delReasonCtrl.text.trim(),
        deleteImmediately: immediate,
      );
      if (res['deleted'] == true) {
        state.resetOnLogout();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Done.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    _syncUser(auth);
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SectionHeader(
          title: 'My Citizen Profile & Privacy',
          subtitle:
              'Manage your personal details, language preference, security, and private data controls.',
        ),
        const SizedBox(height: 14),
        const DisclaimerBanner(
          text:
              'Citizen Privacy Guarantee: CivicEase enforces strict citizen-level data isolation. '
              'Only you can access your uploaded documents, OCR results, checklists, appointments, and queue tokens.',
          icon: Icons.lock_outline_rounded,
        ),
        const SizedBox(height: 20),

        // Personal Details Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    const Text(
                      'Personal Information',
                      style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge.fromStatus(
                          user.emailVerified ? 'Verified' : 'Unverified Email',
                        ),
                        if (!user.emailVerified) ...[
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => showEmailVerificationDialog(context),
                            child: const Text('Verify Email'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: 320,
                      child: TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 320,
                      child: TextField(
                        readOnly: true,
                        controller: TextEditingController(text: user.email),
                        decoration: const InputDecoration(
                          labelText: 'Email Address',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 320,
                      child: TextField(
                        controller: _phoneCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Mobile Number',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 240,
                      child: DropdownButtonFormField<String>(
                        initialValue: _district,
                        decoration: const InputDecoration(
                          labelText: 'District',
                          prefixIcon: Icon(Icons.location_on_outlined),
                        ),
                        items: AppConstants.sriLankaDistricts
                            .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                            .toList(),
                        onChanged: (v) => setState(() => _district = v ?? 'Colombo'),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        initialValue: _language,
                        decoration: const InputDecoration(
                          labelText: 'Preferred Language',
                          prefixIcon: Icon(Icons.translate_rounded),
                        ),
                        items: AppConstants.languageLabels.entries
                            .map((e) =>
                                DropdownMenuItem(value: e.key, child: Text(e.value)))
                            .toList(),
                        onChanged: (v) => setState(() => _language = v ?? 'en'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Browser Push Notifications'),
                  subtitle: const Text(
                    'Show live browser alerts for reminders and queue turn updates.',
                  ),
                  value: _browserNotifs,
                  onChanged: (v) => setState(() => _browserNotifs = v),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _savingProfile ? null : _saveProfile,
                  icon: const Icon(Icons.save_rounded, size: 18),
                  label: Text(_savingProfile ? 'Saving...' : 'Save Profile Changes'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Change Password Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Security & Password (Argon2id Protected)',
                  style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: 300,
                      child: TextField(
                        controller: _curPassCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Current Password',
                          prefixIcon: Icon(Icons.lock_outline_rounded),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 300,
                      child: TextField(
                        controller: _newPassCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'New Password (min 8 chars)',
                          prefixIcon: Icon(Icons.lock_reset_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _savingPassword ? null : _changePassword,
                  icon: const Icon(Icons.key_rounded, size: 18),
                  label: Text(_savingPassword ? 'Updating...' : 'Update Password'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Account Deletion Card
        Card(
          color: CivicTheme.statusDangerBg,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.delete_forever_rounded,
                        color: CivicTheme.statusDanger),
                    SizedBox(width: 8),
                    Text(
                      'Account & Private Document Deletion',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: CivicTheme.statusDanger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  user.deletionRequested
                      ? 'An account deletion request has been logged on your profile. You may also delete immediately below.'
                      : 'Request deletion of your CivicEase citizen account or permanently erase your account and all uploaded private documents right away.',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: CivicTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 300,
                      child: TextField(
                        controller: _delEmailCtrl,
                        decoration: InputDecoration(
                          labelText: 'Confirm your email (${user.email})',
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 300,
                      child: TextField(
                        controller: _delReasonCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Reason (Optional)',
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: CivicTheme.statusDanger,
                        side: const BorderSide(color: CivicTheme.statusDanger),
                      ),
                      onPressed: () => _requestDeletion(immediate: false),
                      child: const Text('Log Deletion Request'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: CivicTheme.statusDanger,
                      ),
                      onPressed: () => _requestDeletion(immediate: true),
                      child: const Text('Delete Account & Documents Immediately'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

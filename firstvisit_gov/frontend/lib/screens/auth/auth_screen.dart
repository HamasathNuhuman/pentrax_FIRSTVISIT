import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/disclaimer_banner.dart';

enum _AuthMode { login, register, forgotPassword }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  _AuthMode _mode = _AuthMode.login;
  final _formKey = GlobalKey<FormState>();

  final _fullNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _resetTokenCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();

  String _district = 'Colombo';
  String _language = 'en';
  bool _obscurePassword = true;
  bool _busy = false;
  String? _statusMessage;
  String? _devResetToken;
  bool _resetCodeSent = false;

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _resetTokenCtrl.dispose();
    _newPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    auth.clearError();
    setState(() {
      _statusMessage = null;
      _busy = true;
    });

    try {
      if (_mode == _AuthMode.login) {
        await auth.login(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      } else if (_mode == _AuthMode.register) {
        await auth.register(
          fullName: _fullNameCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
          phone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
          district: _district,
          preferredLanguage: _language,
        );
      } else if (_mode == _AuthMode.forgotPassword) {
        if (!_resetCodeSent) {
          final res = await auth.forgotPassword(_emailCtrl.text.trim());
          setState(() {
            _resetCodeSent = true;
            _statusMessage = res['message']?.toString();
            _devResetToken = res['dev_reset_token']?.toString();
            if (_devResetToken != null) {
              _resetTokenCtrl.text = _devResetToken!;
            }
          });
        } else {
          final msg = await auth.resetPassword(
            _resetTokenCtrl.text.trim(),
            _newPasswordCtrl.text,
          );
          setState(() {
            _statusMessage = msg;
            _mode = _AuthMode.login;
            _resetCodeSent = false;
            _devResetToken = null;
          });
        }
      }
    } catch (e) {
      setState(() {
        _statusMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Widget _buildHeroPanel() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [CivicTheme.primaryBlue, Color(0xFF0A3A5C), CivicTheme.accentTeal],
        ),
      ),
      padding: const EdgeInsets.all(40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.shield_outlined, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 14),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CivicEase',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    'Sri Lankan Citizen Preparation Platform',
                    style: TextStyle(color: Color(0xFFCFFAFE), fontSize: 13),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 36),
          const Text(
            'Prepare smarter before every citizen service visit.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              height: 1.2,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Organize required documents with AI-guided checklists in English, සිංහල, and தமிழ், '
            'run preliminary OCR checks, track visit readiness, book simulated appointments, '
            'and follow live queues with ML waiting-time predictions.',
            style: TextStyle(
              color: Color(0xFFE0F2FE),
              fontSize: 14.5,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 28),
          for (final item in const [
            (Icons.auto_awesome_rounded, 'AI-Guided Personalized Checklists (Rule-Verified)'),
            (Icons.document_scanner_rounded, 'Preliminary OCR Readability & Field Checks'),
            (Icons.calendar_month_rounded, 'Smart Simulated Appointment Booking & Reminders'),
            (Icons.analytics_rounded, 'Live Digital Queue + Random Forest ML Wait Estimates'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.$1, color: const Color(0xFF99F6E4), size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.$2,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            ),
            child: const Text(
              AppConstants.independentPlatformDisclaimer,
              style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthForm(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isLoading = _busy || auth.loading;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SegmentedButton<_AuthMode>(
                            segments: const [
                              ButtonSegment(
                                value: _AuthMode.login,
                                label: Text('Login'),
                              ),
                              ButtonSegment(
                                value: _AuthMode.register,
                                label: Text('Register'),
                              ),
                            ],
                            selected: {
                              _mode == _AuthMode.register
                                  ? _AuthMode.register
                                  : _AuthMode.login
                            },
                            onSelectionChanged: (s) {
                              auth.clearError();
                              setState(() {
                                _mode = s.first;
                                _statusMessage = null;
                                _resetCodeSent = false;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      _mode == _AuthMode.login
                          ? 'Citizen Sign In'
                          : (_mode == _AuthMode.register
                              ? 'Create Citizen Account'
                              : 'Reset Your Password'),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: CivicTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _mode == _AuthMode.login
                          ? 'Access your private document vault, readiness checklist, and simulated appointments.'
                          : (_mode == _AuthMode.register
                              ? 'Citizen accounts only — strict privacy and personal data isolation.'
                              : 'Enter your registered citizen email to receive a reset token.'),
                      style: const TextStyle(
                        fontSize: 13,
                        color: CivicTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (auth.error != null) ...[
                      DisclaimerBanner(
                        text: auth.error!,
                        icon: Icons.error_outline_rounded,
                        warningStyle: true,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_statusMessage != null) ...[
                      DisclaimerBanner(
                        text: _statusMessage!,
                        icon: Icons.check_circle_outline_rounded,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_mode == _AuthMode.register) ...[
                      TextFormField(
                        controller: _fullNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: (v) =>
                          (v == null || !v.contains('@')) ? 'Enter a valid email address' : null,
                    ),
                    const SizedBox(height: 14),
                    if (_mode != _AuthMode.forgotPassword) ...[
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(_obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () =>
                                setState(() => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: (v) => (v == null || v.length < 8)
                            ? 'Password must be at least 8 characters'
                            : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_mode == _AuthMode.register) ...[
                      TextFormField(
                        controller: _phoneCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Mobile Number (Optional, e.g. +94 77 123 4567)',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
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
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _language,
                              decoration: const InputDecoration(
                                labelText: 'Language',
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
                      const SizedBox(height: 16),
                    ],
                    if (_mode == _AuthMode.forgotPassword && _resetCodeSent) ...[
                      if (_devResetToken != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: CivicTheme.softTealBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SelectableText(
                            'Dev Reset Token: $_devResetToken',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: CivicTheme.accentTeal,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: _resetTokenCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Reset Token',
                          prefixIcon: Icon(Icons.vpn_key_outlined),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Enter reset token' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _newPasswordCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'New Password (min 8 chars)',
                          prefixIcon: Icon(Icons.lock_reset_rounded),
                        ),
                        validator: (v) => (v == null || v.length < 8)
                            ? 'Password must be at least 8 characters'
                            : null,
                      ),
                      const SizedBox(height: 16),
                    ],
                    FilledButton(
                      onPressed: isLoading ? null : _submit,
                      child: isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _mode == _AuthMode.login
                                  ? 'Sign In'
                                  : (_mode == _AuthMode.register
                                      ? 'Create Citizen Account'
                                      : (_resetCodeSent
                                          ? 'Confirm New Password'
                                          : 'Send Password Reset Code')),
                            ),
                    ),
                    const SizedBox(height: 12),
                    if (_mode == _AuthMode.login)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => setState(() {
                            _mode = _AuthMode.forgotPassword;
                            _resetCodeSent = false;
                            _statusMessage = null;
                          }),
                          child: const Text('Forgot password?'),
                        ),
                      ),
                    if (_mode == _AuthMode.forgotPassword)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => setState(() {
                            _mode = _AuthMode.login;
                            _resetCodeSent = false;
                            _statusMessage = null;
                          }),
                          icon: const Icon(Icons.arrow_back_rounded, size: 16),
                          label: const Text('Back to Login'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 940;
    return Scaffold(
      body: isWide
          ? Row(
              children: [
                Expanded(flex: 5, child: _buildHeroPanel()),
                Expanded(flex: 6, child: _buildAuthForm(context)),
              ],
            )
          : SingleChildScrollView(
              child: Column(
                children: [
                  _buildHeroPanel(),
                  _buildAuthForm(context),
                ],
              ),
            ),
    );
  }
}

Future<void> showEmailVerificationDialog(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final tokenCtrl = TextEditingController(text: auth.devVerificationToken ?? '');
  String? feedback;
  bool loading = false;

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.mark_email_read_outlined, color: CivicTheme.accentTeal),
            SizedBox(width: 10),
            Text('Verify Citizen Email'),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Confirm your email address using the verification token sent to your account.',
                style: TextStyle(fontSize: 13.5, color: CivicTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              if (auth.devVerificationToken != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: CivicTheme.softTealBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(
                    'Dev Verification Token: ${auth.devVerificationToken}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: CivicTheme.accentTeal,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: tokenCtrl,
                decoration: const InputDecoration(
                  labelText: 'Verification Token',
                  prefixIcon: Icon(Icons.verified_outlined),
                ),
              ),
              if (feedback != null) ...[
                const SizedBox(height: 10),
                Text(feedback!,
                    style: const TextStyle(
                        fontSize: 12.5, color: CivicTheme.primaryBlue)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: loading
                ? null
                : () async {
                    setModalState(() => loading = true);
                    try {
                      final res = await auth.resendVerification();
                      setModalState(() {
                        tokenCtrl.text =
                            res['dev_verification_token']?.toString() ?? '';
                        feedback = res['message']?.toString();
                      });
                    } catch (e) {
                      setModalState(() => feedback = e.toString());
                    } finally {
                      setModalState(() => loading = false);
                    }
                  },
            child: const Text('Resend Token'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: loading
                ? null
                : () async {
                    setModalState(() => loading = true);
                    try {
                      final msg = await auth.verifyEmail(tokenCtrl.text.trim());
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(msg)));
                      }
                    } catch (e) {
                      setModalState(() => feedback = e.toString());
                    } finally {
                      setModalState(() => loading = false);
                    }
                  },
            child: const Text('Verify Now'),
          ),
        ],
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'auth_repository.dart';
import '../../core/l10n.dart';

/// Forgot password: company URL + email -> OTP -> new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialDomain = ''});

  final String initialDomain;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _repo = AuthRepository();
  late final _domain = TextEditingController(text: widget.initialDomain);
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();

  int _step = 0; // 0 email, 1 otp, 2 new password
  bool _loading = false;
  bool _hide = true;
  String? _error;
  String _baseUrl = '';
  String _sponsorId = '';
  String _userId = '';
  String _userEmail = '';

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await job();
    } on LoginException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Something went wrong. Check your connection.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendOtp() async {
    if (_domain.text.trim().isEmpty || _email.text.trim().isEmpty) {
      setState(() => _error = 'Enter company URL and email');
      return;
    }
    await _run(() async {
      final r = await _repo.sendResetOtp(
        _domain.text.trim(),
        _email.text.trim(),
      );
      _baseUrl = r.baseUrl;
      _sponsorId = r.sponsorId;
      _userId = r.userId;
      _userEmail = r.email;
      setState(() => _step = 1);
    });
  }

  Future<void> _verify() async {
    if (_otp.text.trim().length < 6) {
      setState(() => _error = 'Enter the 6 digit OTP');
      return;
    }
    await _run(() async {
      await _repo.verifyResetOtp(_baseUrl, _sponsorId, _otp.text.trim());
      setState(() => _step = 2);
    });
  }

  Future<void> _reset() async {
    if (_pass.text.length < 5) {
      setState(() => _error = 'Password should be at least 5 characters');
      return;
    }
    if (_pass.text != _confirm.text) {
      setState(() => _error = 'Both passwords should be the same');
      return;
    }
    await _run(() async {
      final msg = await _repo.resetPassword(
        _baseUrl,
        email: _userEmail,
        userId: _userId,
        password: _pass.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      context.pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Forgot password', 'Verify OTP', 'New password'];
    final actions = [_sendOtp, _verify, _reset];
    final labels = ['Send OTP', 'Verify', 'Update password'];
    return Scaffold(
      appBar: AppBar(title: Text(titles[_step])),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_step == 0) ...[
              TextField(
                controller: _domain,
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.language_rounded),
                  hintText: 'Company URL'.tr,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                  hintText: 'Email / phone / sponsor id'.tr,
                ),
              ),
            ] else if (_step == 1) ...[
              Text(
                'Enter the OTP sent to your registered contact.'.tr,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _otp,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.sms_outlined),
                  hintText: 'OTP',
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _loading ? null : _sendOtp,
                  child: Text('Resend OTP'.tr),
                ),
              ),
            ] else ...[
              TextField(
                controller: _pass,
                obscureText: _hide,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  hintText: 'New password'.tr,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _hide
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _confirm,
                obscureText: _hide,
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                  hintText: 'Confirm password'.tr,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : actions[_step],
              child: _loading
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      labels[_step],
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

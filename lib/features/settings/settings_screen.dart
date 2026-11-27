import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../core/session.dart';
import '../../ui/dialogs.dart';
import '../../ui/theme.dart';

/// Settings: Edit Profile, My Documents, Change Password, Logout (same list as RN).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    if (!await confirm(
      context,
      'Are you sure, You want to logout?'.tr,
      yes: 'OK'.tr,
    ))
      return;
    await ref.read(dashboardRepositoryProvider).logout();
    await Session.clear();
    ref.read(sessionProvider.notifier).state = null;
    if (context.mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(sessionProvider)?.userId == '1';
    Widget tile(
      IconData icon,
      String title,
      VoidCallback onTap, {
      String? subtitle,
    }) => Card(
      margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      child: ListTile(
        leading: Icon(icon, size: 28, color: Brand.ink.withValues(alpha: 0.6)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Settings'.tr,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 12),
        children: [
          _SectionLabel('Account'.tr),
          if (!isAdmin)
            tile(
              Icons.person_outline_rounded,
              'Edit Profile'.tr,
              () => context.push('/profile'),
            ),
          tile(
            Icons.note_add_outlined,
            'My Documents'.tr,
            () => context.push('/coming-soon', extra: 'My Documents'),
          ),
          tile(
            Icons.lock_outline_rounded,
            'Change Password'.tr,
            () => context.push('/change-password'),
          ),
          tile(
            Icons.translate_rounded,
            'Language'.tr,
            () => showLanguagePicker(context, ref),
            subtitle: ref.watch(languageProvider).native,
          ),
          tile(Icons.logout_rounded, 'Logout'.tr, () => _logout(context, ref)),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11.5,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w800,
        color: Brand.ink.withValues(alpha: 0.5),
      ),
    ),
  );
}

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends ConsumerState<ChangePasswordScreen> {
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_new.text.length < 6)
      return toast(context, 'Password must be at least 6 characters'.tr);
    if (_new.text != _confirm.text)
      return toast(context, 'Passwords do not match'.tr);
    setState(() => _busy = true);
    try {
      final profile = await ref.read(dashboardRepositoryProvider).profile();
      final json = await ref
          .read(apiProvider)
          .postForm('api/reset-password/mobile', {
            'email_id': profile['email_id'] ?? '',
            'password': _new.text,
            'user_id': ref.read(sessionProvider)!.userId,
          });
      if (!mounted) return;
      toast(context, '${json['Message'] ?? ''}');
      if (json['StatusCode'] == 200) context.pop();
    } catch (_) {
      if (mounted) toast(context, 'Could not change password'.tr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        'Change Password'.tr,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _new,
          obscureText: true,
          decoration: InputDecoration(labelText: 'New password'.tr),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _confirm,
          obscureText: true,
          decoration: InputDecoration(labelText: 'Confirm password'.tr),
        ),
        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Brand.violet),
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Please wait...'.tr : 'Submit'.tr),
        ),
      ],
    ),
  );
}

/// Bottom sheet that lets the user pick the app language; applies and saves it at once.
Future<void> showLanguagePicker(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.of(context).size.height * 0.85,
    ),
    builder: (ctx) => SafeArea(
      child: Consumer(
        builder: (ctx, ref, _) {
          final current = ref.watch(languageProvider);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Choose Language'.tr,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final l in AppLanguage.values)
                      ListTile(
                        title: Text(
                          l.native,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: l == AppLanguage.en ? null : Text(l.english),
                        trailing: l == current
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: Brand.violet,
                              )
                            : null,
                        onTap: () async {
                          await LanguageSettings.save(l);
                          ref.read(languageProvider.notifier).state = l;
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

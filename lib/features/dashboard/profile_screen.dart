import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/repositories.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

/// Technical fields that mean nothing to the user: ids, urls, codes, record source.
bool _hidden(String key) {
  final k = key.toLowerCase();
  if (k.contains('pin_code') || k.contains('pincode') || k.contains('zip')) {
    return false;
  }
  return k == 'id' ||
      k.endsWith('_id') ||
      k.endsWith('_ids') ||
      k.endsWith('_url') ||
      k.endsWith('_code') ||
      k.contains('password') ||
      k.contains('record_source') ||
      k.contains('sponsor_by') ||
      k.contains('created_by') ||
      k.contains('updated_by');
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'My Profile'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: ref.read(dashboardRepositoryProvider).profile(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data ?? {};
          if (snap.hasError || d.isEmpty)
            return Center(child: Text('Could not load profile'.tr));
          // The generated password is part of this record; never show it.
          // Internal ids, URLs and record bookkeeping are hidden too.
          final shown = Map<String, dynamic>.from(d)
            ..removeWhere((k, v) => _hidden(k));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: InitialAvatar(
                  _s(d['full_name']),
                  size: 84,
                  imageUrl: _s(d['profile_pic_url']),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  _s(d['full_name']),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Brand.ink,
                  ),
                ),
              ),
              if (_s(d['role_title']).isNotEmpty)
                Center(child: StatusChip(_s(d['role_title']))),
              const SizedBox(height: 16),
              SoftCard(child: DetailFields(shown)),
            ],
          );
        },
      ),
    );
  }
}

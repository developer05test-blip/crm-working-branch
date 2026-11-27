import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';

import '../core/app_log.dart';
import 'theme.dart';

/// Parses "#RRGGBB" / "RRGGBB" colors coming from the API.
Color? parseHex(Object? v) {
  var s = v?.toString().trim() ?? '';
  if (s.isEmpty) return null;
  s = s.replaceFirst('#', '');
  if (s.length == 6) s = 'FF$s';
  final n = int.tryParse(s, radix: 16);
  return n == null ? null : Color(n);
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.bg, this.fg});

  final String label;
  final Color? bg;
  final Color? fg;

  @override
  Widget build(BuildContext context) {
    final back = bg ?? Brand.violet.withValues(alpha: 0.12);
    final text = fg ?? (bg == null ? Brand.violet : Colors.white);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: text,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class InitialAvatar extends ConsumerWidget {
  const InitialAvatar(this.name, {super.key, this.size = 46, this.imageUrl});

  final String name;
  final double size;

  /// Profile photo; the initial stays as the placeholder and the fallback if it fails.
  final String? imageUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final letter = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final color = Brand.accents[letter.codeUnitAt(0) % Brand.accents.length];
    final initial = Text(
      letter,
      style: TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        fontSize: size * 0.42,
      ),
    );
    final url = (imageUrl ?? '').trim().replaceAll(' ', '%20');
    final hasPhoto = url.startsWith('http');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, color.withValues(alpha: 0.65)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: hasPhoto
          ? Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, e, _) {
                AppLog.add('Image failed: $url ($e)');
                // The API can return photo URLs on another host (e.g. ca.sellxpert.in)
                // where the file is missing; the company's own host serves it.
                final base = ref.read(sessionProvider)?.baseUrl;
                final u = Uri.tryParse(url);
                if (base != null && u != null && u.hasAuthority) {
                  final b = Uri.parse(base);
                  if (b.host != u.host) {
                    return Image.network(
                      u
                          .replace(scheme: b.scheme, host: b.host, port: b.port)
                          .toString(),
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => initial,
                    );
                  }
                }
                return initial;
              },
            )
          : initial,
    );
  }
}

class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding, this.onTap});

  final Widget child;
  final EdgeInsets? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Brand.ink.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: padding ?? const EdgeInsets.all(14),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Gradient pill tab bar used for the follow-up tabs.
class PillTabBar extends StatelessWidget implements PreferredSizeWidget {
  const PillTabBar({
    super.key,
    required this.tabs,
    this.controller,
    this.topGap = 6,
  });

  final List<String> tabs;
  final TabController? controller;

  /// Space above the pills (0 when the screen title sits right above).
  final double topGap;

  @override
  Size get preferredSize => const Size.fromHeight(40);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(16, topGap, 16, 2),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(16),
      ),
      // JJ20261023: scrollable so long labels (Pending visit, Fresh lead...) are never cut.
      child: TabBar(
        controller: controller,
        isScrollable: tabs.length > 3,
        tabAlignment: tabs.length > 3 ? TabAlignment.start : null,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelPadding: const EdgeInsets.symmetric(horizontal: 14),
        indicator: BoxDecoration(
          gradient: Brand.heroGradient,
          borderRadius: BorderRadius.circular(14),
        ),
        tabs: [for (final t in tabs) Tab(height: 30, text: t)],
      ),
    );
  }
}

/// Square "+" button for the app-bar actions; the same look as the Leads / Visits list.
class HeaderAddButton extends StatelessWidget {
  const HeaderAddButton({
    super.key,
    required this.onTap,
    this.icon = Icons.add_rounded,
  });

  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 12, left: 4),
    child: Material(
      color: Brand.violet,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    ),
  );
}

/// The call button used by every list: the same tinted rounded square as the lead list.
class CallIconButton extends StatelessWidget {
  const CallIconButton({super.key, required this.onTap, this.size = 36});

  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Brand.tint(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Brand.tint(0.25)),
      ),
      child: Icon(Icons.call_outlined, size: 18, color: Brand.violet),
    ),
  );
}

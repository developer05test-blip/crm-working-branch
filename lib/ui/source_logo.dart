import 'package:flutter/material.dart';

/// Small round brand logo for a lead source ("Facebook", "Instagram", "99acres"...).
/// Drawn from icons / letters in brand colours, so it needs no image assets or network.
/// Unknown sources fall back to a neutral circle with the first letter.
class SourceLogo extends StatelessWidget {
  const SourceLogo(this.source, {super.key, this.size = 18});

  final String source;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = source.toLowerCase();
    bool has(List<String> keys) => keys.any(s.contains);

    Widget disc(
      Color color, {
      IconData? icon,
      String? text,
      Gradient? gradient,
      Color? fg,
      Color? border,
    }) {
      final c = fg ?? Colors.white;
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: gradient == null ? color : null,
          gradient: gradient,
          shape: BoxShape.circle,
          border: border == null ? null : Border.all(color: border),
        ),
        child: icon != null
            ? Icon(icon, size: size * 0.62, color: c)
            : Text(
                text ?? '',
                style: TextStyle(
                  color: c,
                  fontSize:
                      size * (text != null && text.length > 1 ? 0.46 : 0.6),
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
      );
    }

    if (has(['facebook', 'fb', 'meta']))
      return disc(const Color(0xFF1877F2), text: 'f');
    if (has(['instagram', 'insta'])) {
      return disc(
        Colors.transparent,
        icon: Icons.camera_alt_outlined,
        gradient: const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            Color(0xFFFEDA77),
            Color(0xFFF58529),
            Color(0xFFDD2A7B),
            Color(0xFF8134AF),
          ],
        ),
      );
    }
    if (has(['google', 'adwords', 'ppc'])) {
      return disc(
        Colors.white,
        text: 'G',
        fg: const Color(0xFF4285F4),
        border: const Color(0xFFDADCE0),
      );
    }
    if (has(['whatsapp', 'whats app']))
      return disc(const Color(0xFF25D366), icon: Icons.chat_rounded);
    if (has(['youtube', 'yt']))
      return disc(const Color(0xFFFF0000), icon: Icons.play_arrow_rounded);
    if (has(['linkedin'])) return disc(const Color(0xFF0A66C2), text: 'in');
    if (has(['twitter', 'x.com'])) return disc(Colors.black, text: 'X');
    if (has(['99acres', '99 acres']))
      return disc(const Color(0xFF0A5EB7), text: '99');
    if (has(['magicbricks', 'magic bricks']))
      return disc(const Color(0xFFE31E24), text: 'M');
    if (has(['housing']))
      return disc(const Color(0xFF6C2BD9), icon: Icons.home_rounded);
    if (has(['nobroker', 'no broker']))
      return disc(const Color(0xFFE53935), icon: Icons.home_work_rounded);
    if (has([
      'sulekha',
      'justdial',
      'just dial',
      'indiamart',
      'commonfloor',
      'proptiger',
    ])) {
      return disc(const Color(0xFFF59E0B), icon: Icons.apartment_rounded);
    }
    if (has(['website', 'web', 'online', 'portal', 'landing', 'seo'])) {
      return disc(const Color(0xFF2878D0), icon: Icons.language_rounded);
    }
    if (has(['walk', 'direct', 'visit']))
      return disc(const Color(0xFF16A085), icon: Icons.directions_walk_rounded);
    if (has(['refer', 'broker', 'channel', 'associate', 'partner'])) {
      return disc(const Color(0xFF6B54D6), icon: Icons.handshake_rounded);
    }
    if (has(['call', 'phone', 'ivr', 'cold']))
      return disc(const Color(0xFF22C55E), icon: Icons.call_rounded);
    if (has(['sms', 'message']))
      return disc(const Color(0xFF0EA5E9), icon: Icons.sms_rounded);
    if (has(['mail']))
      return disc(const Color(0xFFEA4335), icon: Icons.mail_rounded);
    if (has(['automation', 'api', 'bot', 'import'])) {
      return disc(const Color(0xFF64748B), icon: Icons.smart_toy_rounded);
    }
    if (has([
      'news',
      'paper',
      'hoarding',
      'banner',
      'pamphlet',
      'flyer',
      'radio',
      'tv',
      'event',
      'exhibition',
    ])) {
      return disc(const Color(0xFFD97706), icon: Icons.campaign_rounded);
    }
    final letter = source.trim().isEmpty ? '?' : source.trim()[0].toUpperCase();
    return disc(const Color(0xFF8FA0B3), text: letter);
  }
}

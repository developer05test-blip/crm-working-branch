import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/app_log.dart';
import '../../core/providers.dart';
import '../../core/l10n.dart';

/// My Team Tree: the company's web tree view for the logged-in user, as in the RN app.
class TeamTreeScreen extends ConsumerStatefulWidget {
  const TeamTreeScreen({super.key});

  @override
  ConsumerState<TeamTreeScreen> createState() => _TeamTreeScreenState();
}

class _TeamTreeScreenState extends ConsumerState<TeamTreeScreen> {
  late final WebViewController _controller;
  var _loading = true;
  String? _error;
  late final String _url;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider)!;
    final base = s.domainUrl.isNotEmpty ? s.domainUrl : s.baseUrl;
    final root = base.endsWith('/') ? base : '$base/';
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (p >= 100 && mounted) setState(() => _loading = false);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (e) {
            AppLog.add(
              'Team tree load failed: ${e.errorCode} ${e.description}',
            );
            if (e.isForMainFrame != false && mounted) {
              setState(() {
                _loading = false;
                _error = e.description;
              });
            }
          },
        ),
      );
    _url = '${root}AssociatedForm/_TreeViewMobile?id=${s.userId}';
    AppLog.add('Team tree -> $_url');
    _controller.loadRequest(Uri.parse(_url));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        'My Team Tree'.tr,
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    body: Stack(
      children: [
        WebViewWidget(controller: _controller),
        if (_error != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Could not load the team tree.'.tr,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        _error = null;
                        _loading = true;
                      });
                      _controller.loadRequest(Uri.parse(_url));
                    },
                    child: Text('Retry'.tr),
                  ),
                ],
              ),
            ),
          ),
        if (_loading) const Center(child: CircularProgressIndicator()),
      ],
    ),
  );
}

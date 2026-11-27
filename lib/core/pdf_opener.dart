import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../ui/dialogs.dart';
import 'app_log.dart';
import '../core/l10n.dart';

/// Downloads a PDF the way RN's `PDFView` does (plain GET, saved locally) and opens the share
/// sheet so it can be viewed, printed or sent. Opening the raw URL in a browser can show a
/// server error for these links.
Future<void> openPdf(
  BuildContext context,
  String url, {
  String name = 'document',
}) async {
  if (url.trim().isEmpty) return toast(context, 'PDF not available'.tr);
  try {
    final res = await Dio().get<List<int>>(
      url.trim(),
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 60),
        validateStatus: (s) => s != null && s < 500,
      ),
    );
    final bytes = res.data ?? const <int>[];
    final isPdf =
        bytes.length > 4 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46;
    if (res.statusCode != 200 || !isPdf) {
      AppLog.add('PDF failed: ${res.statusCode} len=${bytes.length} $url');
      if (context.mounted)
        toast(context, 'PDF not available from the server'.tr);
      return;
    }
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
    final file = File('${Directory.systemTemp.path}/$safe.pdf');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')]),
    );
  } on DioException catch (e) {
    AppLog.add('PDF error: ${e.response?.statusCode} ${e.type.name} $url');
    if (context.mounted) {
      toast(
        context,
        'Could not download the PDF (${e.response?.statusCode ?? e.type.name})',
      );
    }
  } catch (e) {
    AppLog.add('PDF error: $e');
    if (context.mounted) toast(context, 'Could not open the PDF'.tr);
  }
}

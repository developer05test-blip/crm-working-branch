import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ui/dialogs.dart';
import 'app_log.dart';
import 'l10n.dart';

/// File kinds the document screens handle.
enum FileKind { image, pdf, video, other }

FileKind fileKindOf(String pathOrUrl) {
  final ext = pathOrUrl.split('?').first.split('.').last.toLowerCase();
  if (const {'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic'}.contains(ext)) {
    return FileKind.image;
  }
  if (ext == 'pdf') return FileKind.pdf;
  if (const {'mp4', 'mov', 'mkv', 'webm', '3gp', 'avi', 'm4v'}.contains(ext)) {
    return FileKind.video;
  }
  return FileKind.other;
}

String mimeOf(String pathOrUrl) {
  final ext = pathOrUrl.split('?').first.split('.').last.toLowerCase();
  return switch (ext) {
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'mp4' || 'm4v' => 'video/mp4',
    'mov' => 'video/quicktime',
    'mkv' => 'video/x-matroska',
    'webm' => 'video/webm',
    '3gp' => 'video/3gpp',
    'avi' => 'video/x-msvideo',
    _ => 'application/octet-stream',
  };
}

String _clean(String url) => url.trim().replaceAll(' ', '%20');

/// Same URL on the company's own API host: the server can hand out links on another host
/// (e.g. ca.sellxpert.in) where the file is missing.
String? _onHost(String url, String? baseUrl) {
  final u = Uri.tryParse(url);
  final b = baseUrl == null ? null : Uri.tryParse(baseUrl);
  if (u == null || b == null || !u.hasAuthority || b.host == u.host)
    return null;
  return u.replace(scheme: b.scheme, host: b.host, port: b.port).toString();
}

/// Opens the file in the phone's own viewer / browser / video player.
Future<void> viewFile(
  BuildContext context,
  String url, {
  String? baseUrl,
}) async {
  final link = _clean(url);
  if (!link.startsWith('http')) {
    return toast(context, 'File not available'.tr);
  }
  try {
    var ok = await launchUrl(
      Uri.parse(link),
      mode: LaunchMode.externalApplication,
    );
    final alt = _onHost(link, baseUrl);
    if (!ok && alt != null) {
      ok = await launchUrl(
        Uri.parse(alt),
        mode: LaunchMode.externalApplication,
      );
    }
    if (!ok && context.mounted)
      toast(context, 'No app found to open this file'.tr);
  } catch (e) {
    AppLog.add('View file failed: $e $link');
    if (context.mounted) toast(context, 'Could not open the file'.tr);
  }
}

/// Downloads the file, then opens the share sheet so it can be saved, opened or sent.
/// Works for PDF, video and images; unlike `openPdf` nothing here checks the file type.
Future<void> downloadFile(
  BuildContext context,
  String url, {
  String? baseUrl,
  String name = 'document',
}) async {
  final link = _clean(url);
  if (!link.startsWith('http')) {
    return toast(context, 'File not available'.tr);
  }
  toast(context, 'Downloading…'.tr);
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      // A video can take a while on a slow network.
      receiveTimeout: const Duration(minutes: 10),
    ),
  );
  final urls = [link, ?_onHost(link, baseUrl)];
  try {
    for (final u in urls) {
      final seg = Uri.tryParse(u)?.pathSegments.lastOrNull ?? '';
      final base = seg.isEmpty ? name : Uri.decodeComponent(seg);
      final safe = base.replaceAll(RegExp(r'[^A-Za-z0-9_.\-]'), '_');
      final dir = await Directory.systemTemp.createTemp('dl');
      final path = '${dir.path}/$safe';
      try {
        final res = await dio.download(
          u,
          path,
          options: Options(validateStatus: (s) => s != null && s < 500),
        );
        if (res.statusCode != 200) {
          AppLog.add('Download ${res.statusCode}: $u');
          continue;
        }
        if (!context.mounted) return;
        await SharePlus.instance.share(
          ShareParams(files: [XFile(path, mimeType: mimeOf(path))]),
        );
        return;
      } on DioException catch (e) {
        AppLog.add(
          'Download error ${e.response?.statusCode ?? e.type.name}: $u',
        );
      }
    }
    if (context.mounted)
      toast(context, 'File not available from the server'.tr);
  } catch (e) {
    AppLog.add('Download failed: $e');
    if (context.mounted) toast(context, 'Could not download the file'.tr);
  } finally {
    dio.close();
  }
}

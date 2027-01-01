import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fimber/fimber.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info/package_info.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:registro_elettronico/core/infrastructure/localizations/app_localizations.dart';

/// Checks GitHub Releases on app start and offers the update with its
/// changelog. GitHub's `releases/latest` endpoint is unauthenticated and the
/// APK asset link downloads through the browser, so no install-permission
/// plumbing is needed.
// ponytail: linear releases, plain tag != version comparison; add semver
// ordering only if we ever ship multiple release channels.
class AppUpdateChecker {
  static const _repo = 'LNLenost/registro_elettronico';

  static Future<void> check(BuildContext context) async {
    if (kDebugMode || !Platform.isAndroid) return;
    try {
      final res = await Dio().get(
        'https://api.github.com/repos/$_repo/releases/latest',
        options: Options(responseType: ResponseType.json),
      );
      final data = res.data as Map<String, dynamic>;
      final tag = (data['tag_name'] as String? ?? '').replaceFirst('v', '');
      final body = data['body'] as String? ?? '';
      final assets = (data['assets'] as List? ?? [])
          .whereType<Map>()
          .where((a) =>
              (a['name'] as String? ?? '').endsWith('.apk') &&
              // GitHub Releases never ship a Wear build.
              !(a['name'] as String? ?? '').contains('wear'))
          .toList();

      final local = (await PackageInfo.fromPlatform()).version;
      if (tag.isEmpty || !isNewer(tag, local)) return;

      final trans = AppLocalizations.of(context)!;
      final url = assets.isNotEmpty
          ? assets.first['browser_download_url'] as String
          : 'https://github.com/$_repo/releases/latest';
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(trans.translate('update_available_title')!
              .replaceAll('{version}', tag)),
          content: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 300),
            child: SingleChildScrollView(child: Text(body)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(trans.translate('update_later')!),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                launch(url, forceSafariVC: false);
              },
              child: Text(trans.translate('update_download')!),
            ),
          ],
        ),
      );
    } catch (e) {
      // Offline or rate-limited: updates are not critical, stay silent.
      Fimber.i('AppUpdateChecker failed: $e');
    }
  }

  /// Compares 'x.y.z' release tags, missing components count as 0.
  static bool isNewer(String tag, String local) {
    List<int> parse(String v) =>
        v.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final a = parse(tag);
    final b = parse(local);
    for (var i = 0; i < 3; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av > bv;
    }
    return false;
  }
}

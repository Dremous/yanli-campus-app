import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_version.dart';

const _trustedUpdateHosts = {'github.com', 'cdn.jsdelivr.net'};

Uri? _trustedUpdateUri(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final uri = Uri.tryParse(text);
  if (uri == null) return null;
  if (uri.scheme.toLowerCase() != 'https') return null;
  if (uri.host.isEmpty || uri.userInfo.isNotEmpty || uri.port != 443) {
    return null;
  }
  if (!_trustedUpdateHosts.contains(uri.host.toLowerCase())) return null;
  return uri;
}

bool isTrustedUpdateUrl(String raw) => _trustedUpdateUri(raw) != null;

class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.size,
  });

  factory ReleaseAsset.fromJson(Map<String, dynamic> json) {
    final cdn = _trustedUpdateUri(json['cdn_url'] as String? ?? '');
    final github = _trustedUpdateUri(
      json['browser_download_url'] as String? ?? '',
    );
    return ReleaseAsset(
      name: json['name'] as String? ?? '',
      downloadUrl: (cdn ?? github)?.toString() ?? '',
      size: (json['size'] as num?)?.toInt() ?? 0,
    );
  }

  final String name;
  final String downloadUrl;
  final int size;
}

class AppRelease {
  const AppRelease({
    required this.tagName,
    required this.version,
    required this.htmlUrl,
    required this.body,
    required this.publishedAt,
    required this.assets,
  });

  factory AppRelease.fromJson(Map<String, dynamic> json) {
    final tag = json['tag_name'] as String? ?? '';
    final rawAssets = json['assets'] as List<dynamic>? ?? const [];
    final htmlUrl = _trustedUpdateUri(
      json['html_url'] as String? ?? '',
    )?.toString() ?? githubReleasePageUrl;
    return AppRelease(
      tagName: tag,
      version: normalizeVersion(tag),
      htmlUrl: htmlUrl,
      body: json['body'] as String? ?? '',
      publishedAt: DateTime.tryParse(json['published_at'] as String? ?? ''),
      assets: rawAssets
          .whereType<Map<String, dynamic>>()
          .map(ReleaseAsset.fromJson)
          .where((asset) => asset.name.isNotEmpty && asset.downloadUrl.isNotEmpty)
          .toList(growable: false),
    );
  }

  final String tagName;
  final String version;
  final String htmlUrl;
  final String body;
  final DateTime? publishedAt;
  final List<ReleaseAsset> assets;
}

class UpdateCheck {
  const UpdateCheck({
    required this.currentVersion,
    required this.latestVersion,
    required this.release,
    required this.asset,
  });

  final String currentVersion;
  final String latestVersion;
  final AppRelease release;
  final ReleaseAsset? asset;

  bool get hasUpdate => compareVersions(latestVersion, currentVersion) > 0;
}

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

class GithubReleaseClient {
  const GithubReleaseClient({this.endpoint = githubLatestReleaseUrl});

  final String endpoint;

  Future<AppRelease> fetchLatestRelease() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..idleTimeout = const Duration(seconds: 5);
    try {
      final request = await client.getUrl(Uri.parse(endpoint)).timeout(
        const Duration(seconds: 12),
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      request.headers.set(HttpHeaders.userAgentHeader, 'yanli-campus-app');
      final response = await request.close().timeout(
        const Duration(seconds: 12),
      );
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == HttpStatus.forbidden ||
          response.statusCode == HttpStatus.tooManyRequests) {
        throw const UpdateException('GitHub 请求过于频繁，请稍后再试');
      }
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateException('GitHub 返回 ${response.statusCode}');
      }
      final data = jsonDecode(text);
      if (data is! Map<String, dynamic>) {
        throw const UpdateException('GitHub Release 数据格式不正确');
      }
      return AppRelease.fromJson(data);
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw const UpdateException('请求 GitHub 超时，请检查网络');
    } on SocketException {
      throw const UpdateException('无法连接 GitHub，请检查网络');
    } on FormatException {
      throw const UpdateException('GitHub Release 数据格式不正确');
    } finally {
      client.close(force: true);
    }
  }
}

class UpdateService {
  const UpdateService({
    this.client = const GithubReleaseClient(),
    this.cdnClient = const GithubReleaseClient(
      endpoint: cdnReleaseManifestUrl,
    ),
    this.platform,
    this.launch,
  });

  final GithubReleaseClient client;
  final GithubReleaseClient cdnClient;
  final TargetPlatform? platform;
  final Future<bool> Function(Uri uri)? launch;

  Future<UpdateCheck> check({required String currentVersion}) async {
    AppRelease release;
    try {
      release = await cdnClient.fetchLatestRelease();
    } catch (_) {
      release = await client.fetchLatestRelease();
    }
    final effectivePlatform = platform ?? defaultTargetPlatform;
    return UpdateCheck(
      currentVersion: normalizeVersion(currentVersion),
      latestVersion: release.version,
      release: release,
      asset: selectReleaseAsset(release, effectivePlatform),
    );
  }

  Future<void> openDownload(UpdateCheck check) async {
    final assetUri = _trustedUpdateUri(check.asset?.downloadUrl ?? '');
    final pageUri = _trustedUpdateUri(check.release.htmlUrl);
    final uri = assetUri ?? pageUri ?? Uri.parse(githubReleasePageUrl);
    final opener = launch ?? _launchExternal;
    final opened = await opener(uri);
    if (!opened) throw const UpdateException('无法打开下载链接');
  }

  static Future<bool> _launchExternal(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

ReleaseAsset? selectReleaseAsset(AppRelease release, TargetPlatform platform) {
  final suffixes = switch (platform) {
    TargetPlatform.android => const ['android.apk'],
    TargetPlatform.windows => const ['windows-x64.zip', 'windows.zip'],
    TargetPlatform.macOS => const ['macos-unsigned.zip', 'macos.zip'],
    TargetPlatform.iOS => const ['ios-unsigned.zip', 'ios.zip'],
    TargetPlatform.linux => const ['linux-x64.zip', 'linux.zip'],
    _ => null,
  };
  if (suffixes == null) return null;
  for (final asset in release.assets) {
    final name = asset.name.toLowerCase();
    for (final suffix in suffixes) {
      if (name.endsWith(suffix)) return asset;
    }
  }
  return null;
}

String normalizeVersion(String raw) {
  var value = raw.trim();
  if (value.startsWith('v') || value.startsWith('V')) {
    value = value.substring(1);
  }
  final plus = value.indexOf('+');
  if (plus >= 0) value = value.substring(0, plus);
  final dash = value.indexOf('-');
  if (dash >= 0) value = value.substring(0, dash);
  return value;
}

int compareVersions(String a, String b) {
  final left = _versionParts(a);
  final right = _versionParts(b);
  final length = math.max(left.length, right.length);
  for (var i = 0; i < length; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}

List<int> _versionParts(String raw) {
  final value = normalizeVersion(raw);
  return value
      .split(RegExp(r'[^0-9]+'))
      .where((part) => part.isNotEmpty)
      .map(int.parse)
      .toList(growable: false);
}

String summarizeReleaseNotes(String body, {int maxLength = 260}) {
  final lines = body
      .split('\n')
      .map((line) => line.trim())
      .where((line) {
        if (line.isEmpty) return false;
        if (line.startsWith('#') ||
            line.startsWith('|') ||
            line.startsWith('```')) {
          return false;
        }
        return !RegExp(r'^- (版本|构建方式|Actions|源码提交|校验文件)').hasMatch(line);
      })
      .join(' ');
  var text = lines
      .replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]+\)'),
        (match) => match.group(1) ?? '',
      )
      .replaceAll(RegExp(r'\*\*|__|`'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (text.length > maxLength) {
    text = '${text.substring(0, maxLength)}…';
  }
  return text;
}

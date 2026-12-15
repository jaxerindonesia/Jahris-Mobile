import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Versi aplikasi dari hasil build (pubspec `version`, atau
/// `--build-name` / `--build-number` saat build di CI/CD).
class AppVersion {
  const AppVersion({required this.name, required this.build});

  final String name;
  final String build;

  /// Contoh: `v1.2.0` atau `v1.2.0 (45)` bila nomor build tersedia.
  String get label =>
      build.isEmpty || build == '0' ? 'v$name' : 'v$name ($build)';

  /// Contoh: `v1.2.0`.
  String get short => 'v$name';
}

final appVersionProvider = FutureProvider<AppVersion>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return AppVersion(name: info.version, build: info.buildNumber);
});

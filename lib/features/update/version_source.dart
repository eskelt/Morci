import 'package:package_info_plus/package_info_plus.dart';

/// Versión instalada. Se inyecta para poder probar sin plugin.
abstract interface class InstalledVersionSource {
  Future<String> installedVersion();
}

class PackageInfoVersionSource implements InstalledVersionSource {
  @override
  Future<String> installedVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }
}

class FixedVersionSource implements InstalledVersionSource {
  const FixedVersionSource(this.version);

  final String version;

  @override
  Future<String> installedVersion() async => version;
}

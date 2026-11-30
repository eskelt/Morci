/// Version de la app, comparable numéricamente.
///
/// Los tags de GitHub llegan como `v1.0.12` y la versión instalada como
/// `1.0.12` o `1.0.12+7`. Se comparan los números, no las cadenas.
class AppVersion {
  const AppVersion(this.major, this.minor, this.patch, {this.build = 0});

  final int major;
  final int minor;
  final int patch;
  final int build;

  /// Devuelve `null` si la cadena no es una versión reconocible, para no
  /// lanzar nunca una actualización basada en un tag basura.
  static AppVersion? parse(String raw) {
    var text = raw.trim();
    if (text.startsWith('v') || text.startsWith('V')) text = text.substring(1);
    final parts = text.split('+');
    final core = parts.first.split('.');
    if (core.isEmpty) return null;
    final numbers = core.map(int.tryParse).toList();
    if (numbers.any((n) => n == null)) return null;
    final major = numbers[0]!;
    final minor = numbers.length > 1 ? numbers[1]! : 0;
    final patch = numbers.length > 2 ? numbers[2]! : 0;
    final build = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return AppVersion(major, minor, patch, build: build);
  }

  int compareTo(AppVersion other) {
    final byMajor = major.compareTo(other.major);
    if (byMajor != 0) return byMajor;
    final byMinor = minor.compareTo(other.minor);
    if (byMinor != 0) return byMinor;
    final byPatch = patch.compareTo(other.patch);
    if (byPatch != 0) return byPatch;
    return build.compareTo(other.build);
  }

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.major == major &&
      other.minor == minor &&
      other.patch == patch &&
      other.build == build;

  @override
  int get hashCode => Object.hash(major, minor, patch, build);

  @override
  String toString() => '$major.$minor.$patch${build != 0 ? '+$build' : ''}';
}

/// ¿La versión remota es estrictamente más nueva que la instalada?
bool isRemoteNewer(String remoteTag, String installed) {
  final remote = AppVersion.parse(remoteTag);
  final local = AppVersion.parse(installed);
  if (remote == null || local == null) return false;
  return remote.compareTo(local) > 0;
}

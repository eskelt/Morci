import 'package:flutter_test/flutter_test.dart';
import 'package:morci/features/update/app_version.dart';

void main() {
  group('AppVersion.parse', () {
    test('accepta el prefijo v de los tags', () {
      expect(AppVersion.parse('v1.0.12'), const AppVersion(1, 0, 12));
      expect(AppVersion.parse(' 1.0.12 '), const AppVersion(1, 0, 12));
    });

    test('separa el número de build tras el signo +', () {
      expect(AppVersion.parse('1.0.12+7'), const AppVersion(1, 0, 12, build: 7));
    });

    test('rellena los tramos cortos con cero', () {
      expect(AppVersion.parse('2'), const AppVersion(2, 0, 0));
      expect(AppVersion.parse('2.3'), const AppVersion(2, 3, 0));
    });

    test('rechaza cadenas que no son una versión', () {
      expect(AppVersion.parse('latest'), isNull);
      expect(AppVersion.parse('v1.0.x'), isNull);
      expect(AppVersion.parse(''), isNull);
    });
  });

  group('comparación numérica', () {
    test('mayor, menor y empate', () {
      expect(AppVersion.parse('1.2.0')!.compareTo(AppVersion.parse('1.1.9')!), 1);
      expect(AppVersion.parse('1.1.9')!.compareTo(AppVersion.parse('1.2.0')!), -1);
      expect(AppVersion.parse('1.2.0')!.compareTo(AppVersion.parse('v1.2.0+3')!), -1);
    });

    test('remote más nueva que la instalada', () {
      expect(isRemoteNewer('v1.0.42', '1.0.41'), isTrue);
      expect(isRemoteNewer('v1.0.42', '1.0.42'), isFalse);
      expect(isRemoteNewer('v1.0.42', '2.0.0'), isFalse);
    });

    test('un tag basura nunca lanza una actualización', () {
      expect(isRemoteNewer('nightly', '1.0.0'), isFalse);
      expect(isRemoteNewer('v1.0.1', 'no-sé'), isFalse);
    });
  });
}

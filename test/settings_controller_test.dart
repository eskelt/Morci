import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:morci/features/settings/settings_controller.dart';

void main() {
  Future<SettingsController> controllerWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    final prefs = await SharedPreferences.getInstance();
    return SettingsController(SharedPreferencesSettingsStore(prefs));
  }

  test('por defecto sigue el tema del sistema', () async {
    final controller = await controllerWith({});
    await controller.load();
    expect(controller.themeMode, ThemeMode.system);
  });

  test('un valor desconocido cae al tema del sistema', () async {
    final controller = await controllerWith({'theme_mode': 'tarde-antigua'});
    await controller.load();
    expect(controller.themeMode, ThemeMode.system);
  });

  test('elegir Noche se persiste y se recupera al relanzar', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = SettingsController(SharedPreferencesSettingsStore(prefs));
    await controller.load();

    await controller.setThemeMode(ThemeMode.dark);
    expect(prefs.getString('theme_mode'), 'dark');

    final recargado = SettingsController(SharedPreferencesSettingsStore(prefs));
    await recargado.load();
    expect(recargado.themeMode, ThemeMode.dark);
  });

  test('notifica a los oyentes cuando cambia el tema', () async {
    final controller = await controllerWith({});
    await controller.load();

    var notificados = 0;
    controller.addListener(() => notificados++);
    await controller.setThemeMode(ThemeMode.light);
    expect(notificados, 1);

    // Repetir el mismo modo no vuelve a avisar.
    await controller.setThemeMode(ThemeMode.light);
    expect(notificados, 1);
  });
}

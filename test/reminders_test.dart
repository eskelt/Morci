import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:morci/features/reminders/reminder.dart';
import 'package:morci/features/reminders/reminder_scheduler.dart';
import 'package:morci/features/reminders/reminder_texts.dart';
import 'package:morci/features/reminders/reminders_card.dart';
import 'package:morci/features/reminders/reminders_controller.dart';
import 'package:morci/features/settings/settings_controller.dart';

/// Ahora fijo: 25 de noviembre de 2026, 10:00.
DateTime now() => DateTime(2026, 11, 25, 10);

void main() {
  group('plan', () {
    test('programa los próximos días; lo de hoy ya pasado no', () {
      final plan = planNotifications(const [
        Reminder(id: 1, hour: 9, minute: 0),
        Reminder(id: 2, hour: 21, minute: 30),
        Reminder(id: 3, hour: 12, minute: 0, enabled: false),
      ], now());
      final first = plan.where((n) => n.id ~/ 100 == 1).toList();
      final second = plan.where((n) => n.id ~/ 100 == 2).toList();
      expect(first.length, plannedDays - 1, reason: 'las 9:00 de hoy pasaron');
      expect(first.first.when, DateTime(2026, 11, 26, 9));
      expect(second.length, plannedDays);
      expect(second.first.when, DateTime(2026, 11, 25, 21, 30));
      expect(plan.any((n) => n.id ~/ 100 == 3), isFalse, reason: 'apagado');
      expect(plan.map((n) => n.id).toSet().length, plan.length);
    });

    test('cada aviso lleva un texto al azar de ReminderTexts', () {
      final plan = planNotifications(const [
        Reminder(id: 1, hour: 21, minute: 0),
      ], now());
      expect(plan.every((n) => ReminderTexts.bodies.contains(n.body)), isTrue);
      expect(plan.map((n) => n.body).toSet().length, greaterThan(1));
    });

    test('se guarda y se lee igual; lo roto se ignora', () {
      const list = [
        Reminder(id: 1, hour: 8, minute: 5),
        Reminder(id: 4, hour: 22, minute: 0, enabled: false),
      ];
      expect(Reminder.decodeAll(Reminder.encodeAll(list)), list);
      expect(Reminder.decodeAll('no es json'), isEmpty);
      expect(Reminder.decodeAll(null), isEmpty);
    });
  });

  group('controlador', () {
    late InMemorySettingsStore store;
    late InMemoryReminderScheduler scheduler;
    late RemindersController controller;

    setUp(() {
      store = InMemorySettingsStore();
      scheduler = InMemoryReminderScheduler();
      controller = RemindersController(
        store: store,
        scheduler: scheduler,
        clock: now,
      );
    });

    test('añadir guarda, ordena por hora y programa', () async {
      await controller.add(21, 0);
      await controller.add(9, 30);
      expect(controller.reminders.map((r) => r.hour), [9, 21]);
      expect(scheduler.planned, isNotEmpty);

      final again = RemindersController(
        store: store,
        scheduler: InMemoryReminderScheduler(),
        clock: now,
      );
      await again.load();
      expect(again.reminders, controller.reminders);
    });

    test('apagar y quitar dejan de programar', () async {
      await controller.add(21, 0);
      final id = controller.reminders.single.id;
      await controller.setEnabled(id, false);
      expect(scheduler.planned, isEmpty);
      await controller.setEnabled(id, true);
      expect(scheduler.planned, isNotEmpty);
      await controller.remove(id);
      expect(controller.reminders, isEmpty);
      expect(scheduler.planned, isEmpty);
    });

    test('cambiar la hora reprograma', () async {
      await controller.add(21, 0);
      await controller.setTime(controller.reminders.single.id, 22, 15);
      expect(scheduler.planned.first.when, DateTime(2026, 11, 25, 22, 15));
    });

    test('sin permiso se guarda apagado y no se enciende', () async {
      scheduler.allowed = false;
      expect(await controller.add(21, 0), isFalse);
      final r = controller.reminders.single;
      expect(r.enabled, isFalse);
      expect(scheduler.planned, isEmpty);
      expect(await controller.setEnabled(r.id, true), isFalse);
      expect(controller.reminders.single.enabled, isFalse);
    });

    test('como mucho cinco', () async {
      for (var h = 8; h < 8 + Reminder.max + 1; h++) {
        await controller.add(h, 0);
      }
      expect(controller.reminders.length, Reminder.max);
      expect(controller.canAdd, isFalse);
    });
  });

  testWidgets('la tarjeta añade, apaga y quita', (tester) async {
    final scheduler = InMemoryReminderScheduler();
    final controller = RemindersController(
      store: InMemorySettingsStore(),
      scheduler: scheduler,
      clock: now,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<RemindersController>.value(
        value: controller,
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: RemindersCard())),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('add-reminder')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('21:00'), findsOneWidget);

    final id = controller.reminders.single.id;
    await tester.tap(find.byKey(ValueKey('reminder-switch-$id')));
    await tester.pumpAndSettle();
    expect(controller.reminders.single.enabled, isFalse);

    await tester.tap(find.byKey(ValueKey('reminder-remove-$id')));
    await tester.pumpAndSettle();
    expect(find.text('21:00'), findsNothing);
  });
}

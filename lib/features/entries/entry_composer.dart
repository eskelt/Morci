import 'package:flutter/material.dart';

import '../../data/models/entry.dart';
import '../../data/models/tracker.dart';
import '../../data/entry_repository.dart';
import '../../data/tracker_repository.dart';
import '../../data/tracker_sections.dart';
import '../calendar/day_summary.dart';
import '../stats/stats_logic.dart';

/// Qué pasó al intentar guardar.
enum ComposeResult { saved, futureDate, nothingToSave }

/// El borrador de la entrada de hoy: cara, trackers, nota, fecha y hora.
/// Guardar es dos toques: elegir la cara y `save()`.
class EntryComposer extends ChangeNotifier {
  EntryComposer._(this.entries, this.trackers, this._clock, DateTime now)
    : _date = startOfDay(now),
      _time = TimeOfDay(hour: now.hour, minute: now.minute);

  /// [clock] permite fijar el "ahora" en los tests; en la app es el reloj.
  factory EntryComposer({
    required EntryRepository entries,
    required TrackerRepository trackers,
    DateTime Function()? clock,
  }) {
    final c = clock ?? DateTime.now;
    return EntryComposer._(entries, trackers, c, c());
  }

  final EntryRepository entries;
  final TrackerRepository trackers;
  final DateTime Function() _clock;

  DateTime _date;
  TimeOfDay _time;
  int? _mood;
  String _note = '';
  String? _lastError;

  /// Si la fecha o la hora se tocaron a mano. Si no, la entrada se graba con
  /// el momento de guardar: la app puede llevar horas (o días) abierta.
  bool _whenEdited = false;

  /// Id de la entrada que se edita; `null` al crear una nueva.
  int? _editingId;
  final Map<int, double> _logs = <int, double>{};
  List<Tracker> _trackers = <Tracker>[];
  List<TrackerCategory> _categories = <TrackerCategory>[];
  List<MorciEntry> _today = <MorciEntry>[];

  DateTime get date => _date;
  TimeOfDay get time => _time;
  int? get mood => _mood;
  String get note => _note;
  String? get lastError => _lastError;

  /// Trackers activos, en su orden.
  List<Tracker> get activeTrackers => List<Tracker>.from(_trackers);
  List<MorciEntry> get todayEntries => List<MorciEntry>.from(_today);
  Map<int, double> get draftLogs => Map<int, double>.from(_logs);

  bool get canSave => _mood != null || _logs.isNotEmpty;

  /// Editando una entrada guardada (desde el calendario).
  bool get isEditing => _editingId != null;

  /// Carga [entry] en el borrador para editarla; «Guardar» la actualiza.
  void startEditing(MorciEntry entry) {
    _editingId = entry.id;
    _date = startOfDay(entry.date);
    _time = TimeOfDay(hour: entry.loggedAt.hour, minute: entry.loggedAt.minute);
    _whenEdited = true;
    _mood = entry.mood;
    _note = entry.note ?? '';
    _logs
      ..clear()
      ..addEntries(entry.logs.map((l) => MapEntry(l.trackerId, l.value)));
    notifyListeners();
  }

  /// Borrador nuevo fijado a [day] («Añadir entrada a este día»).
  void startOnDay(DateTime day) {
    final now = _clock();
    _date = startOfDay(day);
    _time = TimeOfDay(hour: now.hour, minute: now.minute);
    _whenEdited = true;
    notifyListeners();
  }

  /// Trackers activos por categoría, sin secciones vacías.
  List<TrackerSection> get sections => trackerSections(_categories, _trackers);

  /// Fecha y hora del borrador, juntas.
  DateTime get draftDateTime =>
      DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);

  /// Vuelve a "ahora" salvo que la fecha u hora se hayan editado.
  void _followClock() {
    if (_whenEdited) return;
    final now = _clock();
    _date = startOfDay(now);
    _time = TimeOfDay(hour: now.hour, minute: now.minute);
  }

  /// Se carga la lista de trackers y lo registrado hoy.
  Future<void> load() async {
    _followClock();
    await trackers.ensureSeeded();
    _trackers = await trackers.active();
    if (isEditing) {
      // Al editar, los archivados con valor en la entrada siguen visibles:
      // si no, al guardar se perdería lo registrado.
      _trackers = [
        ..._trackers,
        for (final t in await trackers.all())
          if (t.archived && _logs.containsKey(t.id)) t,
      ];
    }
    _categories = await trackers.categories();
    // Lo elegido de un tracker que se acaba de archivar no se guarda.
    _logs.removeWhere((id, _) => _trackerOf(id) == null);
    _today = await entries.forDay(startOfDay(_clock()));
    await _loadGoals();
    notifyListeners();
  }

  /// Días cumplidos en el periodo en curso, por tracker con meta.
  Map<int, int> _goalDone = const {};

  /// Progreso de la meta de [trackerId] en la semana o el mes en curso;
  /// `null` si no tiene meta.
  int? goalProgress(int trackerId) => _goalDone[trackerId];

  Future<void> _loadGoals() async {
    final withGoal = [
      for (final t in _trackers)
        if (t.goal != null) t,
    ];
    if (withGoal.isEmpty) {
      _goalDone = const {};
      return;
    }
    final today = startOfDay(_clock());
    final from = [
      goalPeriodStart(GoalPeriod.week, today),
      goalPeriodStart(GoalPeriod.month, today),
    ].reduce((a, b) => a.isBefore(b) ? a : b);
    final days = summarizeDays(await entries.inRange(from, today), {
      for (final t in _trackers) t.id!: t,
    });
    _goalDone = {
      for (final t in withGoal) t.id!: goalDone(t, t.goal!.period, days, today),
    };
  }

  void selectMood(int level) {
    _mood = level;
    _lastError = null;
    notifyListeners();
  }

  /// `null` significa "no registrado", estado distinto de "no" y de cero.
  void setTrackerValue(int trackerId, double? value) {
    if (value == null) {
      _logs.remove(trackerId);
    } else {
      final tracker = _trackerOf(trackerId);
      if (tracker == null) return;
      _logs[trackerId] = normalizeTrackerValue(tracker, value);
    }
    _lastError = null;
    notifyListeners();
  }

  /// Sí/no es un interruptor: hecho ↔ no registrado (no hay «no», spec).
  void toggleDone(Tracker tracker) {
    final id = tracker.id ?? 0;
    final done = (_logs[id] ?? 0) >= 0.5;
    setTrackerValue(id, done ? null : 1);
  }

  /// Toca un valor (escala, valor rápido): lo elige, o lo quita si ya era el
  /// elegido. Así cualquier tracker vuelve a «no registrado».
  void toggleValue(int trackerId, double value) {
    setTrackerValue(trackerId, _logs[trackerId] == value ? null : value);
  }

  /// Opciones: toca la opción [index] del [group]. Elegir otra del mismo
  /// grupo la sustituye; tocar la elegida la quita. Sin nada elegido vuelve
  /// a «no registrado».
  void toggleOption(int trackerId, int group, int index) {
    final current = _logs[trackerId];
    final next = (current == null
            ? OptionChoice.none
            : OptionChoice.decode(current))
        .toggle(group, index);
    setTrackerValue(trackerId, next.isEmpty ? null : next.encode());
  }

  void bumpCounter(int trackerId, int delta) {
    final tracker = _trackerOf(trackerId);
    if (tracker == null) return;
    final current = _logs[trackerId] ?? 0;
    final next = normalizeTrackerValue(tracker, current + delta);
    if (next == 0) {
      // 0 vasos registrados es distinto de "no registrado": se queda 0.
      _logs[trackerId] = 0;
    } else {
      _logs[trackerId] = next;
    }
    notifyListeners();
  }

  void bumpDuration(int trackerId, double delta) {
    final tracker = _trackerOf(trackerId);
    if (tracker == null) return;
    final current = _logs[trackerId] ?? 0;
    _logs[trackerId] = normalizeTrackerValue(tracker, current + delta);
    notifyListeners();
  }

  void setNote(String note) {
    _note = note;
    notifyListeners();
  }

  /// Cambia la fecha; los días futuros se rechazan.
  bool setDate(DateTime date) {
    final day = startOfDay(date);
    if (DateTime(
      day.year,
      day.month,
      day.day,
      _time.hour,
      _time.minute,
    ).isAfter(_clock())) {
      _lastError = 'No se puede registrar un día futuro.';
      notifyListeners();
      return false;
    }
    _date = day;
    _whenEdited = true;
    _lastError = null;
    notifyListeners();
    return true;
  }

  /// Cambia la hora; si la fecha y hora caen en el futuro, se rechaza.
  bool setTime(TimeOfDay time) {
    final candidate = DateTime(
      _date.year,
      _date.month,
      _date.day,
      time.hour,
      time.minute,
    );
    if (candidate.isAfter(_clock())) {
      _lastError = 'No se puede registrar un día futuro.';
      notifyListeners();
      return false;
    }
    _time = time;
    _whenEdited = true;
    _lastError = null;
    notifyListeners();
    return true;
  }

  /// Guarda el borrador: mood, trackers y nota, con la fecha y hora elegidas.
  Future<ComposeResult> save() async {
    if (!canSave) {
      _lastError = 'Toca una cara o un tracker primero.';
      notifyListeners();
      return ComposeResult.nothingToSave;
    }
    _followClock();
    if (draftDateTime.isAfter(_clock())) {
      _lastError = 'No se puede registrar un día futuro.';
      notifyListeners();
      return ComposeResult.futureDate;
    }
    final entry = MorciEntry(
      id: _editingId,
      date: _date,
      loggedAt: draftDateTime,
      mood: _mood,
      note: _note.trim().isEmpty ? null : _note.trim(),
      logs: [
        for (final entry in _logs.entries)
          TrackerLog(trackerId: entry.key, value: entry.value),
      ],
    );
    if (isEditing) {
      await entries.update(entry);
    } else {
      await entries.save(entry);
    }
    _editingId = null;
    _mood = null;
    _note = '';
    _logs.clear();
    _lastError = null;
    // La siguiente entrada vuelve a tomar la fecha y hora de cuando se guarde.
    _whenEdited = false;
    _followClock();
    // La lista es la de hoy, aunque se haya guardado un día anterior.
    _today = await entries.forDay(startOfDay(_clock()));
    await _loadGoals();
    notifyListeners();
    return ComposeResult.saved;
  }

  Future<void> deleteEntry(int id) async {
    await entries.delete(id);
    _today = await entries.forDay(startOfDay(_clock()));
    await _loadGoals();
    notifyListeners();
  }

  Tracker? _trackerOf(int id) => _trackers.where((t) => t.id == id).firstOrNull;
}

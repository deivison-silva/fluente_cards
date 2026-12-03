import 'package:equatable/equatable.dart';
import 'package:fluent_cards/features/backup/domain/backup_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AutoBackupState extends Equatable {
  const AutoBackupState({
    this.loaded = false,
    this.folder,
    this.folderLabel,
    this.lastBackupAt,
    this.busy = false,
    this.problem,
  });

  /// Settings read from storage (until then the tile shows nothing wrong).
  final bool loaded;

  /// `null` when automatic backups are off.
  final String? folder;
  final String? folderLabel;
  final DateTime? lastBackupAt;
  final bool busy;

  /// The last attempt failed: what to tell the user.
  final String? problem;

  bool get isOn => folder != null;

  AutoBackupState copyWith({
    bool? loaded,
    ValueGetter<String?>? folder,
    ValueGetter<String?>? folderLabel,
    ValueGetter<DateTime?>? lastBackupAt,
    bool? busy,
    ValueGetter<String?>? problem,
  }) => AutoBackupState(
    loaded: loaded ?? this.loaded,
    folder: folder == null ? this.folder : folder(),
    folderLabel: folderLabel == null ? this.folderLabel : folderLabel(),
    lastBackupAt: lastBackupAt == null ? this.lastBackupAt : lastBackupAt(),
    busy: busy ?? this.busy,
    problem: problem == null ? this.problem : problem(),
  );

  @override
  List<Object?> get props => [
    loaded,
    folder,
    folderLabel,
    lastBackupAt,
    busy,
    problem,
  ];
}

/// Daily backup of the deck into a folder the user chose: one file per
/// day (`fluent_cards_2026-12-03.json`), the last [keepDays] kept.
///
/// It runs when the app opens (if there is no backup from today yet) and
/// when it goes to the background (so today's reviews are in it), at most
/// every [refreshGap].
class AutoBackupCubit extends Cubit<AutoBackupState> {
  AutoBackupCubit({
    required this._storage,
    required this._settings,
    required this._exportJson,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const AutoBackupState());

  static const prefix = 'fluent_cards_';
  static const keepDays = 7;
  static const refreshGap = Duration(minutes: 10);

  final BackupStorage _storage;
  final BackupSettingsStore _settings;
  final Future<String> Function() _exportJson;
  final DateTime Function() _clock;

  /// Reads the settings and backs up if today has no backup yet.
  Future<void> start() async {
    final saved = await _settings.load();
    final folder = saved.folder;
    String? label;
    String? problem;
    if (folder != null) {
      label = await _labelOf(folder);
      if (label == null) problem = _lostAccess;
    }
    if (isClosed) return;
    emit(
      AutoBackupState(
        loaded: true,
        folder: folder,
        folderLabel: label,
        lastBackupAt: saved.lastBackupAt,
        problem: problem,
      ),
    );
    final last = saved.lastBackupAt;
    if (problem == null && (last == null || !_sameDay(last, _clock()))) {
      await backupNow();
    }
  }

  /// The app went to the background: refresh today's file.
  Future<void> onAppHidden() async {
    final last = state.lastBackupAt;
    if (last != null && _clock().difference(last) < refreshGap) return;
    await backupNow();
  }

  /// Asks for a folder, turns backups on and makes the first one.
  /// Returns `false` when the user cancelled.
  Future<bool> chooseFolder() async {
    final String? folder;
    try {
      folder = await _storage.pickFolder();
    } on PlatformException catch (error) {
      emit(state.copyWith(problem: () => _describe(error)));
      return false;
    }
    if (folder == null) return false;
    final label = await _labelOf(folder);
    emit(
      state.copyWith(
        folder: () => folder,
        folderLabel: () => label,
        problem: () => null,
      ),
    );
    await _save();
    await backupNow();
    return true;
  }

  Future<void> turnOff() async {
    emit(
      state.copyWith(
        folder: () => null,
        folderLabel: () => null,
        problem: () => null,
      ),
    );
    await _save();
  }

  /// Writes today's file now. Returns `false` (with [AutoBackupState.problem]
  /// set) when it failed; does nothing when backups are off.
  Future<bool> backupNow() async {
    final folder = state.folder;
    if (folder == null || state.busy || isClosed) return false;
    emit(state.copyWith(busy: true));
    final now = _clock();
    try {
      final json = await _exportJson();
      await _storage.write(folder, fileNameFor(now), json);
      await _prune(folder);
      if (isClosed) return true;
      emit(
        state.copyWith(
          busy: false,
          lastBackupAt: () => now,
          problem: () => null,
        ),
      );
      await _save();
      return true;
    } catch (error) {
      debugPrint('FluentCards: backup failed: $error');
      if (isClosed) return false;
      emit(state.copyWith(busy: false, problem: () => _describe(error)));
      return false;
    }
  }

  /// Opens the share sheet with a fresh copy (Drive, e-mail…).
  Future<void> share() async {
    try {
      await _storage.share(fileNameFor(_clock()), await _exportJson());
    } catch (error) {
      debugPrint('FluentCards: sharing the backup failed: $error');
      emit(state.copyWith(problem: () => 'Não consegui enviar a cópia.'));
    }
  }

  /// Asks for a backup file and returns its text, `null` when cancelled.
  Future<String?> pickBackupFile() => _storage.pickAndReadFile();

  static String fileNameFor(DateTime day) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '$prefix${day.year}-${two(day.month)}-${two(day.day)}.json';
  }

  Future<void> _prune(String folder) async {
    final files = await _storage.list(folder, prefix);
    // Dated names sort oldest first.
    final old = files.where((f) => f.endsWith('.json')).toList();
    if (old.length <= keepDays) return;
    for (final name in old.take(old.length - keepDays)) {
      await _storage.delete(folder, name);
    }
  }

  Future<String?> _labelOf(String folder) async {
    try {
      return await _storage.folderLabel(folder);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() => _settings.save(
    BackupSettings(folder: state.folder, lastBackupAt: state.lastBackupAt),
  );

  static const _lostAccess =
      'Perdi o acesso à pasta do backup. Escolha a pasta de novo.';

  static String _describe(Object error) => error is PlatformException
      ? 'O backup falhou: ${error.message ?? error.code}'
      : 'O backup falhou.';

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

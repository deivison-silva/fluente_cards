import 'package:fluent_cards/features/backup/domain/backup_storage.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [BackupStorage] backed by `BackupChannel.kt` (Storage Access Framework).
class AndroidBackupStorage implements BackupStorage {
  const AndroidBackupStorage();

  static const _channel = MethodChannel(
    'dev.deivisonsilva.fluent_cards/backup',
  );

  @override
  Future<String?> pickFolder() => _channel.invokeMethod<String>('pickFolder');

  @override
  Future<String?> folderLabel(String folder) =>
      _channel.invokeMethod<String>('folderLabel', {'folder': folder});

  @override
  Future<void> write(String folder, String name, String content) =>
      _channel.invokeMethod<void>('write', {
        'folder': folder,
        'name': name,
        'content': content,
      });

  @override
  Future<List<String>> list(String folder, String prefix) async =>
      (await _channel.invokeListMethod<String>('list', {
        'folder': folder,
        'prefix': prefix,
      })) ??
      const [];

  @override
  Future<void> delete(String folder, String name) =>
      _channel.invokeMethod<void>('delete', {'folder': folder, 'name': name});

  @override
  Future<String?> pickAndReadFile() =>
      _channel.invokeMethod<String>('pickFile');

  @override
  Future<void> share(String name, String content) =>
      _channel.invokeMethod<void>('share', {'name': name, 'content': content});
}

class SharedPrefsBackupSettingsStore implements BackupSettingsStore {
  SharedPrefsBackupSettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static const _folder = 'backup.folder';
  static const _last = 'backup.lastAt';

  @override
  Future<BackupSettings> load() async {
    final last = _prefs.getInt(_last);
    return BackupSettings(
      folder: _prefs.getString(_folder),
      lastBackupAt: last == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(last),
    );
  }

  @override
  Future<void> save(BackupSettings settings) async {
    final folder = settings.folder;
    final last = settings.lastBackupAt;
    await (folder == null
        ? _prefs.remove(_folder)
        : _prefs.setString(_folder, folder));
    await (last == null
        ? _prefs.remove(_last)
        : _prefs.setInt(_last, last.millisecondsSinceEpoch));
  }
}

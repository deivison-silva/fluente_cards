/// Where backups go: a folder the user picked on the phone, plus picking a
/// file to restore and sharing a copy with another app (Drive, e-mail…).
///
/// A folder is an opaque id (on Android, a Storage Access Framework URI).
/// Methods throw when the folder can no longer be reached.
abstract interface class BackupStorage {
  /// Asks the user for a folder; `null` when they cancel.
  Future<String?> pickFolder();

  /// The folder's name to show, or `null` when access to it was lost.
  Future<String?> folderLabel(String folder);

  /// Creates [name] in [folder], or replaces it.
  Future<void> write(String folder, String name, String content);

  /// Names in [folder] starting with [prefix], sorted.
  Future<List<String>> list(String folder, String prefix);

  Future<void> delete(String folder, String name);

  /// Asks the user for a file and returns its text; `null` when they cancel.
  Future<String?> pickAndReadFile();

  /// Opens the system share sheet with [content] as a file called [name].
  Future<void> share(String name, String content);
}

/// No storage (tests, unsupported platforms): pickers return nothing.
class NoopBackupStorage implements BackupStorage {
  const NoopBackupStorage();

  @override
  Future<String?> pickFolder() async => null;

  @override
  Future<String?> folderLabel(String folder) async => null;

  @override
  Future<void> write(String folder, String name, String content) async {}

  @override
  Future<List<String>> list(String folder, String prefix) async => const [];

  @override
  Future<void> delete(String folder, String name) async {}

  @override
  Future<String?> pickAndReadFile() async => null;

  @override
  Future<void> share(String name, String content) async {}
}

/// What has to survive restarts: the chosen folder and the last backup.
class BackupSettings {
  const BackupSettings({this.folder, this.lastBackupAt});

  final String? folder;
  final DateTime? lastBackupAt;
}

abstract interface class BackupSettingsStore {
  Future<BackupSettings> load();
  Future<void> save(BackupSettings settings);
}

class InMemoryBackupSettingsStore implements BackupSettingsStore {
  InMemoryBackupSettingsStore([this._settings = const BackupSettings()]);

  BackupSettings _settings;

  @override
  Future<BackupSettings> load() async => _settings;

  @override
  Future<void> save(BackupSettings settings) async => _settings = settings;
}

import 'package:flutter/services.dart';

/// Saving and opening backup files through the system file dialogs.
/// On Android this is the Storage Access Framework (see MainActivity.kt):
/// the user picks the folder — Downloads, Drive… — and no storage
/// permission is needed.
abstract class BackupFiles {
  /// Asks where to save [content] as [fileName]. Returns false when the
  /// user cancels.
  Future<bool> save(String fileName, String content);

  /// Lets the user pick a file and returns its text, or null on cancel.
  Future<String?> open();
}

class PlatformBackupFiles implements BackupFiles {
  const PlatformBackupFiles();

  static const _channel = MethodChannel('campuslife/backup_files');

  @override
  Future<bool> save(String fileName, String content) async =>
      await _channel.invokeMethod<bool>('save', {
        'fileName': fileName,
        'content': content,
      }) ??
      false;

  @override
  Future<String?> open() => _channel.invokeMethod<String>('open');
}

/// Picking an event poster from the phone's images (the same system picker;
/// see MainActivity.kt). Returns a scaled-down JPEG, or null on cancel.
abstract class PosterPicker {
  Future<Uint8List?> pick();
}

class PlatformPosterPicker implements PosterPicker {
  const PlatformPosterPicker();

  @override
  Future<Uint8List?> pick() =>
      PlatformBackupFiles._channel.invokeMethod<Uint8List>('pickImage');
}

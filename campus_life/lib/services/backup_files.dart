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

/// Picking an image from the phone (event posters, the profile photo) with
/// the same system picker; see MainActivity.kt. Returns a JPEG at most
/// [maxSide] px on its longer side, or null on cancel.
abstract class PhotoPicker {
  Future<Uint8List?> pick({int maxSide = 1600});
}

class PlatformPhotoPicker implements PhotoPicker {
  const PlatformPhotoPicker();

  @override
  Future<Uint8List?> pick({int maxSide = 1600}) => PlatformBackupFiles._channel
      .invokeMethod<Uint8List>('pickImage', {'maxSide': maxSide});
}

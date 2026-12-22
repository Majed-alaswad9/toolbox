import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

/// Copies a secret so the system handles it with care. Android leaves it out
/// of the clipboard preview. iOS keeps it off other devices and deletes it
/// after two minutes.
@injectable
class SecretClipboard {
  static const _channel = MethodChannel('com.ma.toolix/clipboard');

  Future<void> copy(String secret) =>
      _channel.invokeMethod<void>('copySecret', secret);
}

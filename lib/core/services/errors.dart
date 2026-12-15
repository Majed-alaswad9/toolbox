import 'dart:io';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

enum AppFailure implements Exception {
  storageFull,
  unsupported,
  unreadable,
  busy,
  cancelled;

  static AppFailure from(Object error) {
    if (error is AppFailure) return error;
    if (error is FileSystemException && error.osError?.errorCode == 28 ||
        error is DatabaseException && error.getResultCode() == 13 ||
        error is PlatformException && error.code == 'ENOSPC') {
      return storageFull;
    }
    if (error is UnsupportedError || error is FormatException) {
      return unsupported;
    }
    return unreadable;
  }
}

/// Keep user paths, file contents and exception messages out of release logs.
void installErrorHandlers() {
  FlutterError.onError = (details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    } else {
      developer.log(
        'Unhandled ${details.exception.runtimeType}',
        name: 'Toolix',
        level: 1000,
      );
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    return true;
  };
}

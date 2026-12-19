import 'dart:io';
import 'package:flutter/services.dart';
import 'session.dart';

typedef OpenLink = Future<void> Function(Uri url);

Future<void> openDesktopLink(Uri url) async {
  if (Platform.isWindows) {
    await const MethodChannel(
      'ai1st/overlay',
    ).invokeMethod<void>('openLink', url.toString());
    return;
  }
  if (!Platform.isMacOS) throw UnsupportedError('macOS required');
  final result = await Process.run('/usr/bin/open', [url.toString()]);
  if (result.exitCode != 0) throw const SourceUnavailable();
}

/// Revalidate the complete identity before handing a URL to the OS.
abstract class LinkedAdapter implements SessionAdapter {
  LinkedAdapter(this.openLink);
  final OpenLink openLink;
  bool _closed = false;
  bool get closed => _closed;
  @override
  void close() {
    _closed = true;
  }

  Future<Uri> resolveLink(Uri uri) async => uri;

  @override
  Future<void> focusSession(SessionSnapshot session) async {
    if (_closed || session.source != source || session.link == null) {
      throw const SourceUnavailable();
    }
    final latest = await loadSnapshot();
    final current = latest.sessions.singleWhere((s) => s.id == session.id);
    if (_closed || current.link != session.link) {
      throw const SourceUnavailable();
    }
    final target = await resolveLink(current.link!);
    if (closed) throw const SourceUnavailable();
    await openLink(target);
  }
}

String requiredId(dynamic value) {
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('Missing identity');
  }
  return value;
}

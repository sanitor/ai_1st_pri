import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'session.dart';

/// Tracks only child commands launched by this adapter. A switch can race
/// Process.start, so invalidate pending starts as well as running commands.
class CliCommands {
  final _running = <Process>{};
  int _generation = 0;

  void cancel() {
    _generation++;
    for (final process in _running) {
      process.kill(ProcessSignal.sigkill);
    }
  }

  Future<({int exitCode, String stdout, String stderr})> run(
    String executable,
    List<String> args,
    Duration timeout,
  ) async {
    final generation = _generation;
    final process = await Process.start(executable, args);
    if (generation != _generation) {
      process.kill(ProcessSignal.sigkill);
      throw const SourceUnavailable();
    }
    _running.add(process);
    try {
      final result = await (
        process.exitCode,
        process.stdout.transform(utf8.decoder).join(),
        process.stderr
            .transform(const Utf8Decoder(allowMalformed: true))
            .join(),
      ).wait.timeout(timeout);
      if (generation != _generation) throw const SourceUnavailable();
      return (exitCode: result.$1, stdout: result.$2, stderr: result.$3);
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      rethrow;
    } finally {
      _running.remove(process);
    }
  }
}

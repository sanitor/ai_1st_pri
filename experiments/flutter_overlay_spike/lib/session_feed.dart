import 'dart:async';
import 'session.dart';

/// Owns exactly one adapter and one retry loop. Old snapshots never cross a
/// source change, a sleep/wake boundary or a disposed desktop window.
class SessionFeed {
  SessionFeed(this.onData, this.onFailure);
  final void Function(SessionList) onData;
  final void Function(Object) onFailure;
  SessionAdapter? _adapter;
  Timer? _timer;
  int _generation = 0;
  bool _ready = false;
  bool _opening = false;

  void stop() {
    _generation++;
    _ready = false;
    _opening = false;
    _timer?.cancel();
    _adapter?.close();
    _adapter = null;
  }

  void start(SessionAdapter adapter) {
    stop();
    _adapter = adapter;
    unawaited(_poll(adapter, _generation));
  }

  Future<void> _poll(SessionAdapter adapter, int generation) async {
    SessionList data;
    try {
      data = await adapter.loadSnapshot();
      if (generation != _generation) return;
      final seen = <String>{};
      for (final seat in data.sessions) {
        if (seat.source != adapter.source || !seen.add(seat.id)) {
          throw const FormatException('Invalid session identity');
        }
      }
    } catch (error) {
      if (generation != _generation) return;
      _ready = false;
      onFailure(error);
      _timer = Timer(
        const Duration(seconds: 5),
        () => _poll(adapter, generation),
      );
      return;
    }
    _ready = true;
    onData(data);
    _timer = Timer(
      const Duration(milliseconds: 2500),
      () => _poll(adapter, generation),
    );
  }

  Future<bool> focus(SessionSnapshot seat) async {
    final adapter = _adapter;
    if (!_ready ||
        _opening ||
        adapter == null ||
        seat.source != adapter.source ||
        !seat.canFocus) {
      return false;
    }
    final generation = _generation;
    _opening = true;
    try {
      await adapter.focusSession(seat);
      return _generation == generation;
    } catch (_) {
      if (_generation != generation) return false;
      rethrow;
    } finally {
      if (_generation == generation) _opening = false;
    }
  }
}

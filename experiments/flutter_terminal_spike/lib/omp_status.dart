import 'dart:convert';

Map<String, dynamic>? _decodeObject(String line) {
  try {
    final value = jsonDecode(line);
    return value is Map<String, dynamic> ? value : null;
  } on FormatException {
    return null;
  }
}

enum OmpSessionState {
  starting,
  working,
  idle,
  waitingUser,
  completed,
  failed,
  stopped,
  unknown,
}

class OmpStatusEvent {
  const OmpStatusEvent({required this.state, required this.eventType});

  final OmpSessionState state;
  final String eventType;
}

/// Maps Oh My Pi's --mode=json event stream to low-frequency UI state.
class OmpJsonStatusAdapter {
  OmpSessionState _state = OmpSessionState.unknown;
  bool _turnCompleted = false;

  OmpSessionState get state => _state;

  OmpStatusEvent? consume(String line) {
    final value = _decodeObject(line);
    if (value == null) return null;

    final eventType = value['type'];
    if (eventType is! String) return null;

    final nextState = switch (eventType) {
      'agent_start' => OmpSessionState.starting,
      'turn_start' ||
      'message_start' ||
      'message_update' ||
      'tool_execution_start' ||
      'tool_execution_end' => OmpSessionState.working,
      'permission_request' ||
      'question' ||
      'input_request' ||
      'waiting_user' => OmpSessionState.waitingUser,
      'turn_end' => OmpSessionState.completed,
      'agent_end' =>
        _turnCompleted ? OmpSessionState.completed : OmpSessionState.stopped,
      'error' || 'agent_error' => OmpSessionState.failed,
      _ => null,
    };

    if (nextState == null) return null;
    _turnCompleted = eventType == 'turn_end';
    _state = nextState;
    return OmpStatusEvent(state: nextState, eventType: eventType);
  }

  /// Maps ACP JSON-RPC notifications and prompt responses to session state.
  OmpStatusEvent? consumeAcp(String line) {
    final value = _decodeObject(line);
    if (value == null) return null;

    if (value['error'] != null) {
      _state = OmpSessionState.failed;
      return const OmpStatusEvent(
        state: OmpSessionState.failed,
        eventType: 'acp_error',
      );
    }

    final method = value['method'];
    if (method == 'session/request_permission') {
      _state = OmpSessionState.waitingUser;
      return const OmpStatusEvent(
        state: OmpSessionState.waitingUser,
        eventType: 'session/request_permission',
      );
    }

    if (method == 'session/update') {
      final params = value['params'];
      final update = params is Map<String, dynamic> ? params['update'] : null;
      if (update is! Map<String, dynamic>) return null;

      final updateType = update['sessionUpdate'];
      final status = update['status'];
      final nextState = switch (updateType) {
        'agent_message_chunk' ||
        'agent_thought_chunk' ||
        'plan' ||
        'tool_call' => OmpSessionState.working,
        'tool_call_update' =>
          status == 'failed' ? OmpSessionState.failed : OmpSessionState.working,
        _ => null,
      };
      if (nextState == null) return null;
      _state = nextState;
      return OmpStatusEvent(state: nextState, eventType: updateType as String);
    }

    final result = value['result'];
    if (result is Map<String, dynamic> && result['stopReason'] != null) {
      _state = OmpSessionState.completed;
      return const OmpStatusEvent(
        state: OmpSessionState.completed,
        eventType: 'session/prompt.completed',
      );
    }

    return null;
  }

  /// Consumes one status record emitted by omp-status-extension.ts.
  OmpStatusEvent? consumeSidecar(String line) {
    final value = _decodeObject(line);
    if (value == null) return null;

    final stateName = value['state'];
    final state = switch (stateName) {
      'starting' => OmpSessionState.starting,
      'idle' => OmpSessionState.idle,
      'working' => OmpSessionState.working,
      'waiting_user' => OmpSessionState.waitingUser,
      'completed' => OmpSessionState.completed,
      'failed' => OmpSessionState.failed,
      'stopped' => OmpSessionState.stopped,
      _ => null,
    };
    final eventType = value['event'];
    if (state == null || eventType is! String) return null;

    _state = state;
    return OmpStatusEvent(state: state, eventType: eventType);
  }
}

import 'session.dart';
import 'thinkrail_adapter.dart';
import 't3_adapter.dart';

/// Construct only the selected source. The Orca instance is injected to keep
/// the original native activation and test runners separate from web links.
SessionAdapter createSource(
  SessionSource source,
  SessionAdapter orca,
  List<String> folders,
) => switch (source) {
  SessionSource.orca => orca,
  SessionSource.thinkRail => ThinkRailAdapter(),
  SessionSource.t3code => T3CodeAdapter(folders),
};

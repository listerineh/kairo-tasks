/// "En foco" in Juntos (docs/specs/groups-goals/SPEC-supabase-platform.md,
/// slice 4): shares when I am in a focus round and shows which friends are.
///
/// Best effort: nothing here throws, and nothing waits on it. Offline it
/// simply shares nothing and sees nobody.
abstract class FocusPresence {
  /// Tells my friends I am focusing until [until]. Replaces an earlier share.
  Future<void> share({required DateTime until});

  /// Stops sharing.
  Future<void> stop();

  /// Friend id → when their focus round ends, for the friends in
  /// [friendIds] focusing now. Cancelling the subscription stops listening.
  Stream<Map<String, DateTime>> watch(List<String> friendIds);
}

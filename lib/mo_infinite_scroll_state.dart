/// Represents the three distinct UI states that both infinite scroll widgets
/// can be in at any given moment.
///
/// Used to decide which placeholder widget (if any) should be shown.
enum MoInfiniteScrollState {
  /// A fetch is in progress and no items have been loaded yet (first load).
  loading,

  /// At least one fetch completed successfully but returned zero items total.
  empty,

  /// The last fetch threw an error.
  error,
}

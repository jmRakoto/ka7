/// Where this build of Ka7 is published, set at build time with
/// `--dart-define=KA7_DISTRIBUTION=github|store`.
enum Distribution {
  /// GitHub releases: Ka7 looks for its own updates.
  github,

  /// APKPure, Uptodown…: the store updates the app, Ka7 never asks GitHub.
  store;

  /// The build option; empty (not given) is [github].
  /// Throws [ArgumentError] on any other value, so a typo fails the build's
  /// first launch instead of shipping a store APK that calls GitHub.
  static Distribution parse(String value) =>
      switch (value.trim().toLowerCase()) {
        '' || 'github' => github,
        'store' => store,
        _ => throw ArgumentError.value(value, 'KA7_DISTRIBUTION'),
      };

  /// Whether Ka7 looks for a newer version on GitHub.
  bool get checksUpdates => this == github;
}

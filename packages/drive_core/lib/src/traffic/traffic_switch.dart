/// Traffic switch (specs/traffic.md v8 "Vypínač provozu"): traffic cars, trams and police run
/// only when the player wants them ([userOn]) or the run ignores the player's choice
/// ([ignoreUser]: benchmark, demo), and no race has closed the track ([suppressed], Z5).
bool trafficLive({required bool userOn, required bool suppressed, required bool ignoreUser}) =>
    !suppressed && (userOn || ignoreUser);

/// The one switch of a client: holds the three inputs and calls [listeners] with the new [live]
/// whenever it changes. Traffic, trams and police read [live].
/// Starts all on: user on, not suppressed, not ignoring the user.
class TrafficSwitch {
  bool _userOn = true;
  bool _suppressed = false;
  bool _ignoreUser = false;

  /// Called with the new value of [live] when it changes.
  final List<void Function(bool live)> listeners = [];

  bool get userOn => _userOn;
  set userOn(bool v) => _set(() => _userOn = v);

  /// Set by a race for its whole run (Z5): no traffic, trams or police whatever the setting.
  bool get suppressed => _suppressed;
  set suppressed(bool v) => _set(() => _suppressed = v);

  bool get ignoreUser => _ignoreUser;
  set ignoreUser(bool v) => _set(() => _ignoreUser = v);

  bool get live => trafficLive(userOn: _userOn, suppressed: _suppressed, ignoreUser: _ignoreUser);

  void _set(void Function() change) {
    final before = live;
    change();
    final now = live;
    if (now == before) return;
    for (final f in [...listeners]) {
      f(now);
    }
  }
}

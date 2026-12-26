import 'package:flutter/foundation.dart';

import '../../../core/utils/observable_controller.dart';

/// Bridges a pure-Dart [SupportsObservable] to Flutter's [Listenable].
class ObservableListenable implements Listenable {
  const ObservableListenable(this._observable);

  final SupportsObservable _observable;

  @override
  void addListener(VoidCallback listener) => _observable.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _observable.removeListener(listener);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ObservableListenable &&
          identical(other._observable, _observable));

  @override
  int get hashCode => identityHashCode(_observable);
}

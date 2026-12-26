/// Callback invoked when a [SupportsObservable] updates its state.
typedef StateListener = void Function();

/// Pure Dart observable base class for framework-independent domain controllers.
class SupportsObservable {
  final List<StateListener> _listeners = <StateListener>[];
  bool _disposed = false;

  bool get isDisposed => _disposed;
  bool get hasListeners => _listeners.isNotEmpty;

  void addListener(StateListener listener) {
    if (_disposed) {
      return;
    }
    _listeners.add(listener);
  }

  void removeListener(StateListener listener) {
    if (_disposed) {
      return;
    }
    _listeners.remove(listener);
  }

  void notifyListeners() {
    if (_disposed || _listeners.isEmpty) {
      return;
    }
    final List<StateListener> snapshot = List<StateListener>.of(_listeners);
    for (final StateListener listener in snapshot) {
      if (_disposed) {
        return;
      }
      listener();
    }
  }

  void dispose() {
    _disposed = true;
    _listeners.clear();
  }
}

import 'package:flutter/foundation.dart';

import 'app_failure.dart';

/// Read-only state: the newest load wins. Do not use to coordinate mutations.
/// Reset or recreate this controller when its owning account/record changes.
class LoadController<T> extends ChangeNotifier {
  LoadController({
    required Future<T> Function() load,
    AppFailure Function(Object error)? mapFailure,
  }) : _load = load,
       _mapFailure = mapFailure ?? _defaultFailure;

  final Future<T> Function() _load;
  final AppFailure Function(Object error) _mapFailure;
  T? _data;
  AppFailure? _failure;
  bool _isLoading = false;
  bool _disposed = false;
  int _generation = 0;

  T? get data => _data;
  AppFailure? get failure => _failure;
  bool get isLoading => _isLoading;

  static AppFailure _defaultFailure(Object error) => error is AppFailure
      ? error
      : const AppFailure(
          code: 'load_failed',
          message: 'Could not load this information. Please try again.',
        );

  bool _isCurrent(int generation) => !_disposed && generation == _generation;

  Future<void> refresh() async {
    if (_disposed) return;
    final generation = ++_generation;
    _isLoading = true;
    _failure = null;
    notifyListeners();
    // A listener can synchronously reset or dispose the controller.
    if (!_isCurrent(generation)) return;

    try {
      final result = await _load();
      if (!_isCurrent(generation)) return;
      _data = result;
    } catch (error) {
      if (!_isCurrent(generation)) return;
      _failure = _mapFailure(error);
    } finally {
      if (_isCurrent(generation)) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void reset() {
    if (_disposed) return;
    _generation++;
    _data = null;
    _failure = null;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}

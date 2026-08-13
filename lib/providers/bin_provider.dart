import 'package:flutter/material.dart';
import '../models/bin_model.dart';
import '../services/bin_service.dart';

/// Provider managing active bins, modifications, and location-based sorting.
class BinProvider extends ChangeNotifier {
  final BinService _binService;

  bool _isLoading = false;
  String? _errorMessage;

  BinProvider(this._binService);

  // Getters
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Exposes the stream of all bins.
  Stream<List<BinModel>> streamBins() {
    return _binService.streamBins();
  }

  /// Exposes the stream of active bins.
  Stream<List<BinModel>> streamActiveBins() {
    return _binService.streamActiveBins();
  }

  /// Streams a single bin by its ID — used by the bin detail screen.
  Stream<BinModel> streamSingleBin(String binId) {
    return _binService.streamSingleBin(binId);
  }

  /// Adds a new bin to the campus layout.
  Future<void> addBin(BinModel bin) async {
    _setLoading(true);
    _clearError();
    try {
      await _binService.addBin(bin);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Updates details of an existing bin.
  Future<void> updateBin(BinModel bin) async {
    _setLoading(true);
    _clearError();
    try {
      await _binService.updateBin(bin);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Updates the fill level of a bin.
  Future<void> updateFillLevel(String binId, String fillLevel) async {
    _setLoading(true);
    _clearError();
    try {
      await _binService.updateFillLevel(binId, fillLevel);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Sets fill level of a bin to empty and registers an emptied timestamp.
  Future<void> markEmptied(String binId) async {
    _setLoading(true);
    _clearError();
    try {
      await _binService.markEmptied(binId);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Deletes a bin.
  Future<void> deleteBin(String binId) async {
    _setLoading(true);
    _clearError();
    try {
      await _binService.deleteBin(binId);
    } catch (e) {
      _setError(e.toString());
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  /// Sorts bins list based on geographic proximity to coordinates.
  List<BinModel> sortByProximity(List<BinModel> bins, double lat, double lng) {
    return _binService.sortByDistance(bins, lat, lng);
  }

  // State helpers
  void _setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  void _setError(String msg) {
    _errorMessage = msg;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}

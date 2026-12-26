import '../core/supabase/supabase_config.dart';
import '../core/constants/db_tables.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/distance_utils.dart';
import '../models/bin_model.dart';
import '../models/notification_model.dart';
import 'notification_service.dart';

/// Pure service managing campus collection bins.
class BinService {
  final NotificationService _notificationService;

  BinService(this._notificationService);

  /// Streams all bins (active, damaged, or removed).
  Stream<List<BinModel>> streamBins() {
    return supabase.from(DbTables.bins).stream(primaryKey: ['id']).map((rows) {
      return rows
          .map((row) => BinModel.fromMap(row, row['id'] as String))
          .toList();
    });
  }

  /// Streams active bins on campus.
  Stream<List<BinModel>> streamActiveBins() {
    return supabase
        .from(DbTables.bins)
        .stream(primaryKey: ['id'])
        .eq('status', AppConstants.binStatusActive)
        .map((rows) {
          return rows
              .map((row) => BinModel.fromMap(row, row['id'] as String))
              .toList();
        });
  }

  /// Streams a single bin by its ID — used by the bin detail screen.
  Stream<BinModel> streamSingleBin(String binId) {
    return supabase
        .from(DbTables.bins)
        .stream(primaryKey: ['id'])
        .eq('id', binId)
        .map((rows) {
          if (rows.isEmpty) {
            throw 'Bin does not exist';
          }
          return BinModel.fromMap(rows.first, rows.first['id'] as String);
        });
  }

  /// Adds a new campus waste bin.
  Future<void> addBin(BinModel bin) async {
    try {
      await supabase.from(DbTables.bins).insert({
        'id': bin.binId,
        ...bin.toMap(),
      });
    } catch (e) {
      throw 'Failed to add bin: ${e.toString()}';
    }
  }

  /// Updates all core details of a bin.
  Future<void> updateBin(BinModel bin) async {
    try {
      final snapshot = await supabase
          .from(DbTables.bins)
          .select()
          .eq('id', bin.binId)
          .maybeSingle();
      final previousLevel = (snapshot?['fillLevel'] as String?)?.toLowerCase();

      await supabase
          .from(DbTables.bins)
          .update(bin.toMap())
          .eq('id', bin.binId);

      final newLevel = bin.fillLevel.toLowerCase();
      if (snapshot != null && previousLevel != newLevel) {
        try {
          await _notificationService.broadcast(
            NotificationModel(
              notificationId: '',
              title: newLevel == AppConstants.fillFull
                  ? 'Bin Full Nearby 🗑️'
                  : 'Bin Emptied 🎉',
              body: newLevel == AppConstants.fillFull
                  ? '${bin.name} at ${bin.locationName} is full. Please use another bin.'
                  : '${bin.name} at ${bin.locationName} has been emptied and is ready for use.',
              type: AppConstants.notificationStatusUpdate,
              createdAt: DateTime.now(),
            ),
          );
        } catch (e) {
          print('BinService: updateBin broadcast notification failed: $e');
        }
      }
    } catch (e) {
      throw 'Failed to update bin: ${e.toString()}';
    }
  }

  /// Quick update of a bin's fill level (empty or full). This is the sole
  /// mechanism that changes a bin's confirmed status — live-propagates to
  /// every listener via the existing bin streams.
  ///
  /// When this is a genuine transition of the fill level, we broadcast a
  /// push notification to all users telling them about the new status.
  Future<void> updateFillLevel(String binId, String fillLevel) async {
    try {
      final snapshot = await supabase
          .from(DbTables.bins)
          .select()
          .eq('id', binId)
          .maybeSingle();
      final previousLevel = (snapshot?['fillLevel'] as String?)?.toLowerCase();

      await supabase
          .from(DbTables.bins)
          .update({'fillLevel': fillLevel})
          .eq('id', binId);

      final newLevel = fillLevel.toLowerCase();
      if (snapshot != null && previousLevel != newLevel) {
        final bin = BinModel.fromMap(snapshot, binId);
        try {
          await _notificationService.broadcast(
            NotificationModel(
              notificationId: '',
              title: newLevel == AppConstants.fillFull
                  ? 'Bin Full Nearby 🗑️'
                  : 'Bin Emptied 🎉',
              body: newLevel == AppConstants.fillFull
                  ? '${bin.name} at ${bin.locationName} is full. Please use another bin.'
                  : '${bin.name} at ${bin.locationName} has been emptied and is ready for use.',
              type: AppConstants.notificationStatusUpdate,
              createdAt: DateTime.now(),
            ),
          );
        } catch (e) {
          print(
            'BinService: updateFillLevel broadcast notification failed: $e',
          );
        }
      }
    } catch (e) {
      throw 'Failed to update fill level: ${e.toString()}';
    }
  }

  /// Marks a bin as emptied. Sets fill level back to 'empty' and updates the lastEmptiedAt timestamp.
  Future<void> markEmptied(String binId) async {
    try {
      final snapshot = await supabase
          .from(DbTables.bins)
          .select()
          .eq('id', binId)
          .maybeSingle();
      final previousLevel = (snapshot?['fillLevel'] as String?)?.toLowerCase();

      await supabase
          .from(DbTables.bins)
          .update({
            'fillLevel': AppConstants.fillEmpty,
            'lastEmptiedAt': AppDateUtils.serverTimestamp(),
          })
          .eq('id', binId);

      if (snapshot != null && previousLevel != AppConstants.fillEmpty) {
        final bin = BinModel.fromMap(snapshot, binId);
        try {
          await _notificationService.broadcast(
            NotificationModel(
              notificationId: '',
              title: 'Bin Emptied 🎉',
              body:
                  '${bin.name} at ${bin.locationName} has been emptied and is ready for use.',
              type: AppConstants.notificationStatusUpdate,
              createdAt: DateTime.now(),
            ),
          );
        } catch (e) {
          print('BinService: markEmptied broadcast notification failed: $e');
        }
      }
    } catch (e) {
      throw 'Failed to mark bin as emptied: ${e.toString()}';
    }
  }

  /// Deletes a bin from the catalog.
  Future<void> deleteBin(String binId) async {
    try {
      await supabase.from(DbTables.bins).delete().eq('id', binId);
    } catch (e) {
      throw 'Failed to delete bin: ${e.toString()}';
    }
  }

  /// Proximity utility: sorts a list of bins by distance to the user's coordinates.
  /// Employs the Haversine formula.
  List<BinModel> sortByDistance(List<BinModel> bins, double lat, double lng) {
    final sortedList = List<BinModel>.from(bins);
    sortedList.sort((a, b) {
      final distA = DistanceUtils.calculateDistance(
        lat,
        lng,
        a.latitude,
        a.longitude,
      );
      final distB = DistanceUtils.calculateDistance(
        lat,
        lng,
        b.latitude,
        b.longitude,
      );
      return distA.compareTo(distB);
    });
    return sortedList;
  }
}

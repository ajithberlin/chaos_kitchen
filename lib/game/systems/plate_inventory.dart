import 'dart:collection';

/// Authoritative ownership of a fixed set of reusable plates.
/// A plate is clean, in the kitchen, queued dirty, or reserved by one washer.
class PlateInventory {
  PlateInventory(int count) : total = count {
    if (count < 1 || count > 64) throw ArgumentError.value(count, 'count');
    _clean.addAll(List.generate(count, (id) => id));
  }

  final int total;
  final Queue<int> _clean = Queue<int>();
  final Set<int> _inUse = {};
  final Queue<int> _dirty = Queue<int>();
  final Map<int, _Wash> _washers = {};
  final Set<int> _workedThisFrame = {};

  int get cleanCount => _clean.length;
  int get dirtyCount => _dirty.length;
  int get washingCount => _washers.length;
  int get inUseCount => _inUse.length;
  int get dirtyTotal => dirtyCount + washingCount;

  int? takeClean() {
    if (_clean.isEmpty) return null;
    final id = _clean.removeFirst();
    _inUse.add(id);
    return id;
  }

  bool returnClean(int id) {
    if (!_inUse.remove(id)) return false;
    _clean.addLast(id);
    return true;
  }

  bool queueDirty(int id) {
    if (!_inUse.remove(id)) return false;
    _dirty.addLast(id);
    return true;
  }

  void beginFrame() => _workedThisFrame.clear();

  /// One worker per washer per simulation frame; no passive progress.
  bool wash(int station, int chef, double dt, double duration) {
    if (!dt.isFinite || dt <= 0 || !duration.isFinite || duration <= 0) {
      return false;
    }
    if (!_workedThisFrame.add(station)) return false;
    var work = _washers[station];
    if (work == null) {
      if (_dirty.isEmpty) return false;
      work = _Wash(_dirty.removeFirst(), 0);
      _washers[station] = work;
    }
    work.progress += dt / duration;
    if (work.progress < 1) return false;
    _washers.remove(station);
    _clean.addLast(work.plate);
    return true;
  }

  double progressAt(int station) => _washers[station]?.progress ?? 0;
  int? plateAt(int station) => _washers[station]?.plate;

  Map<String, dynamic> toJson() => {
        'total': total,
        'clean': _clean.toList(),
        'inUse': _inUse.toList(),
        'dirty': _dirty.toList(),
        'washers': {
          for (final entry in _washers.entries)
            '${entry.key}': {
              'plate': entry.value.plate,
              'progress': entry.value.progress
            },
        },
      };

  factory PlateInventory.fromJson(Map<String, dynamic> json) {
    final result = PlateInventory(json['total'] as int);
    List<int> ids(String key) => (json[key] as List).cast<int>();
    result._clean
      ..clear()
      ..addAll(ids('clean'));
    result._inUse.addAll(ids('inUse'));
    result._dirty.addAll(ids('dirty'));
    final washers = (json['washers'] as Map).cast<String, dynamic>();
    for (final entry in washers.entries) {
      final work = (entry.value as Map).cast<String, dynamic>();
      final progress = (work['progress'] as num).toDouble();
      if (!progress.isFinite || progress < 0 || progress >= 1) {
        throw const FormatException('Invalid washing progress');
      }
      result._washers[int.parse(entry.key)] =
          _Wash(work['plate'] as int, progress);
    }
    final all = [
      ...result._clean,
      ...ids('inUse'),
      ...result._dirty,
      ...result._washers.values.map((w) => w.plate)
    ];
    if (all.length != result.total ||
        all.toSet().length != result.total ||
        all.any((id) => id < 0 || id >= result.total)) {
      throw const FormatException('Plate inventory does not conserve stock');
    }
    return result;
  }
}

class _Wash {
  _Wash(this.plate, this.progress);
  final int plate;
  double progress;
}

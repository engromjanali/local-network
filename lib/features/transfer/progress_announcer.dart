import '../../l10n/l10n.dart';
import 'transfer.dart';

/// What screen readers hear about downloads: progress at 25% steps and when
/// a file is done (docs/PLAN.md §18.4). Pure logic; the caller announces.
class ProgressAnnouncer {
  final _lastStep = <String, int>{};

  /// Messages for changes since the last call.
  List<String> update(AppLocalizations l, Iterable<Transfer> transfers) {
    final out = <String>[];
    for (final t in transfers) {
      if (t.status == TransferStatus.completed) {
        if (_lastStep[t.id] != null && _lastStep[t.id] != 4) {
          out.add(l.downloadDone(t.fileName));
        }
        _lastStep[t.id] = 4;
        continue;
      }
      if (t.status != TransferStatus.transferring) continue;
      final step = (t.fraction * 4).floor().clamp(0, 3);
      final last = _lastStep[t.id];
      if (last == null) {
        _lastStep[t.id] = step; // first sighting: no noise
      } else if (step > last) {
        _lastStep[t.id] = step;
        out.add(l.progressAnnounce(t.fileName, step * 25));
      }
    }
    return out;
  }
}

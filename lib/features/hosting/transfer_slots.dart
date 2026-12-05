import 'dart:async';
import 'dart:collection';

/// Thrown when every slot is busy and the wait queue is full.
class SlotsFull implements Exception {
  const SlotsFull();
}

/// Limits how many downloads the host serves at once; the rest wait in a
/// bounded queue (docs/PLAN.md §11.5: 3 served, 20 queued).
class TransferSlots {
  TransferSlots({this.maxActive = 3, this.maxQueued = 20});

  final int maxActive;
  final int maxQueued;
  int _active = 0;
  final _waiting = Queue<Completer<void>>();

  int get active => _active;
  int get queued => _waiting.length;

  /// Waits for a free slot. Throws [SlotsFull] at once if the queue is full,
  /// or [TimeoutException] if no slot frees up within [timeout].
  Future<void> acquire({Duration timeout = const Duration(seconds: 60)}) async {
    if (_active < maxActive) {
      _active++;
      return;
    }
    if (_waiting.length >= maxQueued) throw const SlotsFull();
    final waiter = Completer<void>();
    _waiting.add(waiter);
    try {
      await waiter.future.timeout(timeout);
    } on TimeoutException {
      // Got a slot just as we timed out: give it back.
      if (!_waiting.remove(waiter)) {
        release();
      }
      rethrow;
    }
  }

  void release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeFirst().complete(); // hand the slot over directly
    } else if (_active > 0) {
      _active--;
    }
  }
}

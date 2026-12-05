import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lan_share/features/hosting/transfer_slots.dart';

void main() {
  test(
    'serves up to maxActive, queues the rest in order, rejects when full',
    () async {
      final slots = TransferSlots(maxActive: 2, maxQueued: 1);
      await slots.acquire();
      await slots.acquire();
      var queuedGotSlot = false;
      final queued = slots.acquire().then((_) => queuedGotSlot = true);
      expect(slots.queued, 1);
      await expectLater(slots.acquire(), throwsA(isA<SlotsFull>()));
      slots.release();
      await queued;
      expect(queuedGotSlot, isTrue);
      expect(slots.active, 2);
      slots.release();
      slots.release();
      expect(slots.active, 0);
    },
  );

  test('a waiter that times out leaves the queue', () async {
    final slots = TransferSlots(maxActive: 1, maxQueued: 5);
    await slots.acquire();
    await expectLater(
      slots.acquire(timeout: const Duration(milliseconds: 20)),
      throwsA(isA<TimeoutException>()),
    );
    expect(slots.queued, 0);
    slots.release();
    expect(slots.active, 0);
  });
}

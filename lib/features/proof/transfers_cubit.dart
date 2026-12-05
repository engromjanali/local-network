import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors/app_exception.dart';
import '../transfer/transfer.dart';
import '../transfer/transfer_manager.dart';

class TransfersState {
  const TransfersState({
    this.active = const [],
    this.history = const [],
    this.message,
  });

  final List<Transfer> active;
  final List<Transfer> history;
  final String? message;
}

/// Transfers tab: active downloads and history.
class TransfersCubit extends Cubit<TransfersState> {
  TransfersCubit(this.manager)
    : super(TransfersState(active: manager.active, history: manager.history)) {
    _sub = manager.changes.listen((_) => _sync());
  }

  final TransferManager manager;
  late final StreamSubscription<void> _sub;

  void _sync({String? message}) {
    if (isClosed) return;
    emit(
      TransfersState(
        active: manager.active,
        history: manager.history,
        message: message,
      ),
    );
  }

  Future<void> cancel(String id) => manager.cancel(id);

  Future<void> resume(String id) async {
    try {
      await manager.resume(id);
    } on AppException catch (e) {
      _sync(message: e.message);
    }
  }

  Future<void> remove(String id) => manager.remove(id);

  Future<void> clearHistory() => manager.clearHistory();

  @override
  Future<void> close() async {
    await _sub.cancel();
    return super.close();
  }
}

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Every transfer, active or finished (docs/PLAN.md §15).
///
/// Peer address and fingerprint are kept so an interrupted download can be
/// resumed after an app restart (the session token is not: the user enters
/// the PIN again).
@DataClassName('TransferRow')
class Transfers extends Table {
  TextColumn get id => text()();

  /// `download` for now; `upload` / `serve` arrive with two-way sharing.
  TextColumn get direction => text().withDefault(const Constant('download'))();
  TextColumn get peerId => text()();
  TextColumn get peerName => text()();
  TextColumn get peerHost => text()();
  IntColumn get peerPort => integer()();
  TextColumn get peerFingerprint => text()();
  TextColumn get fileId => text()();
  TextColumn get fileName => text()();
  TextColumn get mimeType =>
      text().withDefault(const Constant('application/octet-stream'))();
  IntColumn get totalBytes => integer()();
  IntColumn get transferredBytes => integer().withDefault(const Constant(0))();

  /// A [TransferStatus] name.
  TextColumn get status => text()();
  TextColumn get errorCode => text().nullable()();
  TextColumn get errorMessage => text().nullable()();
  TextColumn get etag => text()();
  TextColumn get expectedSha256 => text().nullable()();
  TextColumn get finalPath => text().nullable()();
  BoolColumn get verified => boolean().withDefault(const Constant(false))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [Transfers])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// The app's on-disk database.
  factory AppDatabase.open() => AppDatabase(driftDatabase(name: 'lanshare'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX transfers_status ON transfers (status)',
      );
      await customStatement(
        'CREATE INDEX transfers_created ON transfers (created_at)',
      );
    },
    // Future schema versions add steps here, one per version.
    onUpgrade: (m, from, to) async {},
  );
}

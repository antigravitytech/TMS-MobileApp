import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/guest_visit.dart';
import '../domain/visit_pass.dart';
import '../domain/visitor_setup.dart';
import 'guest_visits_repository.dart';

class _MockVisits {
  final visits = <GuestVisit>[];
  final locations = <GuestLocation>[];
  var next = 1;
}

class MockGuestVisitsStore {
  final _byScope = <String, _MockVisits>{};
}

/// Self check-in visits seeded around today and kept for the session.
/// Exports are built here as CSV, and posters as a simple PDF. Makes no
/// network requests.
class MockGuestVisitsRepository implements GuestVisitsRepository {
  MockGuestVisitsRepository(this._store, {required this.scope});

  final MockGuestVisitsStore _store;
  final String scope;

  _MockVisits get _data => _store._byScope.putIfAbsent(scope, _seed);

  _MockVisits _seed() {
    final d = _MockVisits();
    final now = DateTime.now();
    GuestVisit visit(
      String guest,
      int minutesAgo,
      VisitStatus status, {
      String reason = 'Meeting',
      String host = '',
      int party = 1,
      int? stayed,
      bool flagged = false,
      String phone = '',
    }) {
      final at = now.subtract(Duration(minutes: minutesAgo));
      return GuestVisit(
        id: 'gv-${d.next++}',
        guest: guest,
        checkInAt: at,
        status: status,
        reason: reason,
        host: host,
        partySize: party,
        location: 'Lagos HQ',
        phone: phone,
        flagged: flagged,
        checkOutAt: stayed == null ? null : at.add(Duration(minutes: stayed)),
      );
    }

    d.visits.addAll([
      visit(
        'Jane Doe',
        15,
        VisitStatus.inBuilding,
        host: 'Tunde Bakare',
        party: 2,
        phone: '+2348035550142',
      ),
      visit('Emeka Obi', 52, VisitStatus.inBuilding, reason: 'Delivery'),
      visit(
        'Halima Yusuf',
        95,
        VisitStatus.inBuilding,
        reason: 'Interview',
        host: 'Sarah Johnson',
      ),
      visit(
        'Sola Ade',
        180,
        VisitStatus.checkedOut,
        host: 'David Mensah',
        stayed: 40,
      ),
      visit(
        'Ifeoma Nwosu',
        240,
        VisitStatus.forceCheckedOut,
        reason: 'Contractor / Maintenance',
        stayed: 120,
      ),
      visit(
        'Test entry',
        300,
        VisitStatus.voided,
        reason: 'Other',
        stayed: 0,
        flagged: true,
      ),
      visit('Musa Bello', 60 * 26, VisitStatus.autoClosed, reason: 'Personal'),
      visit(
        'Kemi Lawal',
        60 * 27,
        VisitStatus.checkedOut,
        host: 'Amaka Eze',
        stayed: 1,
        flagged: true,
      ),
    ]);
    d.locations.add((
      id: 'loc-1',
      name: 'Lagos HQ',
      address: '12 Marina, Lagos Island',
    ));
    return d;
  }

  @override
  Future<VisitCapabilities> capabilities() async => (
    view: true,
    checkout: true,
    flag: true,
    voidVisit: true,
    delete: true,
    export: true,
  );

  bool _matches(GuestVisit v, VisitFilter f) {
    final day = DateTime(v.checkInAt.year, v.checkInAt.month, v.checkInAt.day);
    final q = f.search.trim().toLowerCase();
    return (f.status == null || v.status == f.status) &&
        (f.reason == null || v.reason == f.reason) &&
        !day.isBefore(f.from) &&
        !day.isAfter(f.to) &&
        (q.isEmpty ||
            v.guest.toLowerCase().contains(q) ||
            v.phone.contains(q) ||
            v.email.toLowerCase().contains(q));
  }

  @override
  Future<List<GuestVisit>> visits(VisitFilter filter) async => [
    for (final v in _data.visits)
      if (_matches(v, filter)) v,
  ]..sort((a, b) => b.checkInAt.compareTo(a.checkInAt));

  @override
  Future<InBuilding> inBuilding() async {
    final inside = [
      for (final v in _data.visits)
        if (v.status == VisitStatus.inBuilding) v,
    ];
    return (
      people: inside.fold<int>(0, (n, v) => n + v.partySize),
      visits: inside,
    );
  }

  GuestVisit _put(GuestVisit v) {
    final list = _data.visits;
    list[list.indexWhere((x) => x.id == v.id)] = v;
    return v;
  }

  @override
  Future<GuestVisit> checkOut(GuestVisit visit, {String note = ''}) async =>
      _put(
        visit.copyWith(
          status: VisitStatus.forceCheckedOut,
          checkOutAt: DateTime.now(),
        ),
      );

  @override
  Future<GuestVisit> flag(
    GuestVisit visit,
    bool flagged, {
    String note = '',
  }) async => _put(visit.copyWith(flagged: flagged));

  @override
  Future<GuestVisit> voidVisit(GuestVisit visit, {String note = ''}) async =>
      _put(visit.copyWith(status: VisitStatus.voided));

  @override
  Future<void> delete(GuestVisit visit) async =>
      _data.visits.removeWhere((v) => v.id == visit.id);

  @override
  Future<Uint8List> export(VisitFilter filter, ExportFormat format) async {
    if (format == ExportFormat.xlsx) {
      throw const VisitorRefused(
        'Excel exports come from the server. Use CSV in the preview.',
      );
    }
    String cell(Object v) => '"${'$v'.replaceAll('"', '""')}"';
    final rows = [
      ['Visitor', 'Group', 'Reason', 'Host', 'Check-in', 'Check-out', 'Status'],
      for (final v in await visits(filter))
        [
          v.guest,
          v.partySize,
          v.reason,
          v.host,
          v.checkInAt.toIso8601String(),
          v.checkOutAt?.toIso8601String() ?? '',
          v.status.code,
        ],
    ];
    return Uint8List.fromList(
      utf8.encode(rows.map((r) => r.map(cell).join(',')).join('\n')),
    );
  }

  @override
  Future<List<GuestLocation>> locations() async => List.of(_data.locations);

  @override
  Future<void> saveLocation({
    String? id,
    required String name,
    String address = '',
  }) async {
    final list = _data.locations;
    final location = (
      id: id ?? 'loc-${_data.next++}',
      name: name,
      address: address,
    );
    final i = list.indexWhere((l) => l.id == id);
    if (i >= 0) {
      list[i] = location;
    } else {
      list.add(location);
    }
  }

  @override
  Future<void> deleteLocation(GuestLocation location) async =>
      _data.locations.removeWhere((l) => l.id == location.id);

  @override
  Future<Uint8List> asset(EntryPoint entry, EntryAsset asset) async {
    if (asset == EntryAsset.png) {
      throw const VisitorRefused(
        'QR images come from the server. Download the poster in the preview.',
      );
    }
    final doc = pw.Document()
      ..addPage(
        pw.Page(
          pageFormat: asset == EntryAsset.posterA4
              ? PdfPageFormat.a4
              : PdfPageFormat.letter,
          build: (_) => pw.Center(
            child: pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text('Scan to check in', style: pw.TextStyle(fontSize: 34)),
                pw.SizedBox(height: 30),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: entry.url,
                  width: 300,
                  height: 300,
                ),
                pw.SizedBox(height: 24),
                pw.Text(entry.url, style: const pw.TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ),
      );
    return doc.save();
  }
}

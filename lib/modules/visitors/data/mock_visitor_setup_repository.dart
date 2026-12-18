import '../domain/visit_pass.dart';
import '../domain/visitor_setup.dart';
import 'visitor_setup_repository.dart';

class _MockSetup {
  _MockSetup(this.settings);
  final desks = <DeskSetup>[];
  CheckinSettings settings;
  var entries = <EntryPoint>[];
  final roles = <String, GuestRole>{};
  final audit = <GuestAuditEntry>[];
  var seeded = false;
  var next = 1;
}

class MockVisitorSetupStore {
  final _byScope = <String, _MockSetup>{};
}

/// Desks, the guest page and access kept in memory per workspace, seeded
/// like the web prototype. Makes no network requests.
class MockVisitorSetupRepository implements VisitorSetupRepository {
  MockVisitorSetupRepository(
    this._store, {
    required this.scope,
    required this.name,
    required this.people,
  });

  final MockVisitorSetupStore _store;
  final String scope, name;
  final Future<List<(String, String)>> Function() people;

  Future<_MockSetup> _data() async {
    final data = _store._byScope.putIfAbsent(
      scope,
      () => _MockSetup(
        CheckinSettings(
          displayName: name,
          welcome: 'Welcome to $name! Please check in below.',
          consent: '$name records your visit for safety and security.',
          reasons: const [
            'Meeting',
            'Interview',
            'Delivery',
            'Contractor / Maintenance',
            'Personal',
            'Other',
          ],
        ),
      ),
    );
    if (data.seeded) return data;
    data.seeded = true;
    final team = await people();
    (String, String) at(int i) =>
        team.isEmpty ? ('me', name) : team[i % team.length];
    data.desks.addAll([
      DeskSetup(
        id: 'desk-gen',
        name: 'Front office',
        code: 'GEN',
        directions: 'Ground floor, reception',
        receivers: [at(0)],
        isDefault: true,
      ),
      DeskSetup(
        id: 'desk-fin',
        name: 'Finance',
        code: 'FIN',
        directions: '3rd floor, room 4',
        receivers: [at(1)],
      ),
      DeskSetup(
        id: 'desk-log',
        name: 'Logistics',
        code: 'LOG',
        directions: 'Warehouse office, block B',
        receivers: [at(2)],
      ),
    ]);
    data.entries = [
      EntryPoint(
        id: 'ep-1',
        slug: 'k7Qm2xRp',
        url: 'https://app.sabipipu.com/g/k7Qm2xRp',
      ),
    ];
    final now = DateTime.now();
    data.audit.addAll([
      (
        at: now.subtract(const Duration(hours: 3)),
        action: 'FORCE_CHECKOUT',
        actor: at(0).$2,
        detail: 'Checked out Sade Martins',
      ),
      (
        at: now.subtract(const Duration(days: 1, hours: 2)),
        action: 'SETTINGS_CHANGE',
        actor: at(0).$2,
        detail: 'Welcome message',
      ),
    ]);
    return data;
  }

  void _log(_MockSetup d, String action, String detail) => d.audit.insert(0, (
    at: DateTime.now(),
    action: action,
    actor: 'You',
    detail: detail,
  ));

  @override
  Future<List<DeskSetup>> desks() async => List.of((await _data()).desks);

  @override
  Future<void> saveDesk(DeskSetup desk) async {
    final d = await _data();
    final code = desk.code.toUpperCase();
    if (d.desks.any((x) => x.code == code && x.id != desk.id)) {
      throw VisitorRefused('$code is already used by another desk.');
    }
    final saved = DeskSetup(
      id: desk.id ?? 'desk-${d.next++}',
      name: desk.name,
      code: code,
      directions: desk.directions,
      receivers: desk.receivers,
      isDefault: desk.isDefault || d.desks.isEmpty,
    );
    final kept = [
      for (final x in d.desks)
        if (x.id != saved.id)
          saved.isDefault
              ? DeskSetup(
                  id: x.id,
                  name: x.name,
                  code: x.code,
                  directions: x.directions,
                  receivers: x.receivers,
                )
              : x,
    ];
    final i = d.desks.indexWhere((x) => x.id == saved.id);
    d.desks
      ..clear()
      ..addAll(kept);
    d.desks.insert(i < 0 ? d.desks.length : i, saved);
  }

  @override
  Future<void> deleteDesk(DeskSetup desk) async {
    if (desk.isDefault) {
      throw const VisitorRefused('Make another desk the default first.');
    }
    (await _data()).desks.removeWhere((x) => x.id == desk.id);
  }

  @override
  Future<CheckinSettings> settings() async => (await _data()).settings;

  @override
  Future<CheckinSettings> saveSettings(CheckinSettings settings) async {
    final d = await _data();
    _log(d, 'SETTINGS_CHANGE', 'Guest page settings');
    return d.settings = settings;
  }

  @override
  Future<List<EntryPoint>> entryPoints() async =>
      List.of((await _data()).entries);

  @override
  Future<void> regenerate(EntryPoint entry) async {
    final d = await _data();
    final slug =
        'Q${DateTime.now().millisecondsSinceEpoch % 9000000 + 1000000}';
    d.entries = [
      EntryPoint(
        id: 'ep-${d.next++}',
        slug: slug,
        url: 'https://app.sabipipu.com/g/$slug',
      ),
      for (final e in d.entries)
        EntryPoint(
          id: e.id,
          slug: e.slug,
          url: e.url,
          location: e.location,
          active: e.id == entry.id ? false : e.active,
        ),
    ];
    _log(d, 'REGENERATE_QR', 'Replaced ${entry.slug}');
  }

  @override
  Future<List<GuestAccess>> access() async {
    final d = await _data();
    final team = await people();
    return [
      for (final (i, (id, n)) in team.indexed)
        (
          id: id,
          name: n,
          email: '${n.split(' ').first.toLowerCase()}@example.com',
          role: d.roles[id] ?? (i == 0 ? GuestRole.full : GuestRole.none),
          photo: null,
        ),
    ];
  }

  @override
  Future<void> setAccess(GuestAccess person, GuestRole role) async {
    if (person.role == GuestRole.full) {
      throw const VisitorRefused('Owners and admins already have full access.');
    }
    (await _data()).roles[person.id] = role;
  }

  @override
  Future<List<GuestAuditEntry>> auditLog({String? action}) async => [
    for (final e in (await _data()).audit)
      if (action == null || e.action == action) e,
  ];
}

part of 'visitors_repository.dart';

/// The prototype's guests: Folake waiting at reception, Bayo expected.
class MockVisitorsRepository implements VisitorsRepository {
  var _next = 42;

  late final List<VisitPass> _passes = () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      VisitPass(
        id: 'mock-folake',
        code: 'GEN-F4AD',
        guest: 'Folake Adebayo',
        purpose: 'Interview · Backend engineer role',
        validOn: today,
        status: 'waiting',
        arrivedAt: now.subtract(const Duration(minutes: 2)),
        canAnswer: true,
      ),
      VisitPass(
        id: 'mock-bayo',
        code: 'B2X-81P',
        guest: 'Bayo Ogunleye',
        purpose: '14:00 · Supplier visit',
        validOn: today,
        status: 'expected',
        canAnswer: true,
      ),
    ];
  }();

  /// Other hosts' guests, which only the front desk sees.
  late final List<VisitPass> _others = () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    VisitPass pass(
      String id,
      String code,
      String guest,
      String status, {
      String host = '',
      String desk = 'Front office',
      String purpose = '',
      int minutesAgo = 0,
      int party = 1,
    }) => VisitPass(
      id: id,
      code: code,
      guest: guest,
      validOn: today,
      status: status,
      purpose: purpose,
      host: host,
      desk: desk,
      partySize: party,
      arrivedAt: status == 'expected'
          ? null
          : now.subtract(Duration(minutes: minutesAgo)),
    );
    return [
      pass(
        'mock-john',
        'FIN-J54E',
        'John Okafor',
        'expected',
        host: 'Ngozi Adeyemi',
        desk: 'Finance',
        purpose: 'Audit documents',
      ),
      pass(
        'mock-tunde',
        'LOG-XPZG',
        'Tunde Lawal',
        'expected',
        host: 'Amaka Eze',
        desk: 'Logistics',
        purpose: 'Delivery',
      ),
      pass(
        'mock-amaka',
        'LOG-AUDP',
        'Amaka Bello',
        'waiting',
        host: 'Amaka Eze',
        desk: 'Logistics',
        purpose: 'Meeting',
        minutesAgo: 3,
      ),
      pass(
        'mock-kunle',
        'GEN-K2LM',
        'Kunle Ade',
        'inside',
        host: 'David Mensah',
        purpose: 'Vendor demo',
        minutesAgo: 48,
        party: 2,
      ),
      pass(
        'mock-sade',
        'GEN-S9QA',
        'Sade Martins',
        'left',
        host: 'Sarah Johnson',
        purpose: 'Interview',
        minutesAgo: 140,
      ),
    ];
  }();

  @override
  Duration? get polling => null;

  @override
  Future<List<VisitPass>> passes({bool desk = false}) async => desk
      ? [
          for (final p in [..._passes, ..._others]) p.copyWith(canDesk: true),
        ]
      : List.of(_passes);

  @override
  Future<VisitPass> invite(
    GuestInvite invite, {
    String? deskId,
    bool walkIn = false,
    int partySize = 1,
    String? phone,
    String? hostId,
  }) async {
    final pass = VisitPass(
      id: 'mock-${_next++}',
      code: 'K7Q-${_next}M',
      phone: phone ?? '',
      guest: invite.name,
      purpose: invite.purpose,
      validOn: invite.day,
      status: walkIn ? 'waiting' : 'expected',
      arrivedAt: walkIn ? DateTime.now() : null,
      canAnswer: true,
      partySize: partySize,
    );
    _passes.insert(0, pass);
    return pass;
  }

  @override
  Future<VisitPass> answer(
    VisitPass pass,
    GuestAnswer answer, {
    int minutes = 10,
    String note = '',
  }) async {
    final updated = pass.copyWith(
      holdUntil: () => answer == GuestAnswer.hold
          ? DateTime.now().add(Duration(minutes: minutes))
          : null,
      status: switch (answer) {
        GuestAnswer.admit => 'admitted',
        GuestAnswer.hold => 'on_hold',
        GuestAnswer.decline => 'declined',
      },
    );
    final i = _passes.indexWhere((p) => p.id == pass.id);
    if (i >= 0) _passes[i] = updated;
    return updated;
  }

  @override
  Future<List<VisitorDesk>> desks() async => const [
    (id: 'mock-desk', name: 'Front office', code: 'GEN', isDefault: true),
  ];

  @override
  Future<VisitPass> findPass(String code) async {
    final wanted = code.replaceAll('-', '').toUpperCase();
    return [..._passes, ..._others].firstWhere(
      (p) => p.code.replaceAll('-', '').toUpperCase() == wanted,
      orElse: () => throw const VisitorRefused(
        'No pass with that code. Check it with the guest.',
      ),
    );
  }

  @override
  Future<VisitPass> act(VisitPass pass, PassAction action) async {
    final updated = pass.copyWith(
      arrivedAt: action == PassAction.arrive ? DateTime.now() : null,
      status: switch (action) {
        PassAction.arrive || PassAction.ping => 'waiting',
        PassAction.inside => 'inside',
        PassAction.leave => 'left',
        PassAction.cancel => 'cancelled',
      },
    );
    for (final list in [_passes, _others]) {
      final i = list.indexWhere((p) => p.id == pass.id);
      if (i >= 0) list[i] = updated;
    }
    return updated;
  }
}

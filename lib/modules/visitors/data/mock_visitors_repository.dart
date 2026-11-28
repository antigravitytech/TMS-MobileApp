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

  @override
  Duration? get polling => null;

  @override
  Future<List<VisitPass>> passes({bool desk = false}) async => List.of(_passes);

  @override
  Future<VisitPass> invite(
    GuestInvite invite, {
    String? deskId,
    bool walkIn = false,
    int partySize = 1,
  }) async {
    final pass = VisitPass(
      id: 'mock-${_next++}',
      code: 'K7Q-${_next}M',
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
  Future<VisitPass> answer(VisitPass pass, GuestAnswer answer) async {
    final updated = VisitPass(
      id: pass.id,
      code: pass.code,
      guest: pass.guest,
      purpose: pass.purpose,
      validOn: pass.validOn,
      arrivedAt: pass.arrivedAt,
      canAnswer: pass.canAnswer,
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
    return _passes.firstWhere(
      (p) => p.code.replaceAll('-', '').toUpperCase() == wanted,
      orElse: () => throw const VisitorRefused(
        'No pass with that code. Check it with the guest.',
      ),
    );
  }

  @override
  Future<VisitPass> act(VisitPass pass, PassAction action) async {
    final updated = VisitPass(
      id: pass.id,
      code: pass.code,
      guest: pass.guest,
      purpose: pass.purpose,
      validOn: pass.validOn,
      arrivedAt: action == PassAction.arrive ? DateTime.now() : pass.arrivedAt,
      canAnswer: pass.canAnswer,
      canDesk: pass.canDesk,
      partySize: pass.partySize,
      status: switch (action) {
        PassAction.arrive || PassAction.ping => 'waiting',
        PassAction.inside => 'inside',
        PassAction.leave => 'left',
        PassAction.cancel => 'cancelled',
      },
    );
    final i = _passes.indexWhere((p) => p.id == pass.id);
    if (i >= 0) _passes[i] = updated;
    return updated;
  }
}

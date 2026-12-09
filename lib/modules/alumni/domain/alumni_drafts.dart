import '../../workspace/domain/workspace_amount.dart';

/// Why an Alumni form can't be saved yet, or why a write was refused
/// because the record changed.
enum AlumniDuesInputError implements Exception {
  name,
  members,
  amount,
  paid,
  changed,
  notice,
  committee,
  todo,
}

/// "Add pledge", as on the web: the amount pledged, what's already paid,
/// an optional due date and note. Money is in kobo.
typedef AlumniPledge = ({int amount, int paid, DateTime? due, String note});

/// Reads the pledge form. The pledge must be above zero and what's paid
/// can't be negative or more than the pledge.
AlumniPledge parseAlumniPledge({
  required String amount,
  required String paid,
  DateTime? due,
  String note = '',
}) {
  final pledged = parseWorkspaceAmount(amount);
  if (pledged == null || pledged <= 0) throw AlumniDuesInputError.amount;
  final already = paid.trim().isEmpty ? 0 : parseWorkspaceAmount(paid);
  if (already == null || already < 0 || already > pledged) {
    throw AlumniDuesInputError.paid;
  }
  return (amount: pledged, paid: already, due: due, note: note.trim());
}

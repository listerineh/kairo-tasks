import 'package:equatable/equatable.dart';

/// What can be reported. The names are the ones the server stores.
enum ReportKind { activity, photo, profile, group }

/// Why. The names are the ones the server stores.
enum ReportReason { offensive, private, spam, other }

/// What is being reported, and whose it is.
class ReportTarget extends Equatable {
  const ReportTarget({
    required this.kind,
    required this.id,
    required this.personName,
  });

  final ReportKind kind;

  /// The activity, the task of the photo, the person or the group.
  final String id;

  /// Who made it, to offer blocking them; empty when unknown.
  final String personName;

  @override
  List<Object?> get props => [kind, id, personName];
}

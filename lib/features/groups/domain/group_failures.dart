import '../../../core/errors/failures.dart';

/// 20 people are in the group already.
class GroupFullFailure extends Failure {
  const GroupFullFailure({super.message = 'The group is full'});
}

/// I am in 20 groups already.
class TooManyGroupsFailure extends Failure {
  const TooManyGroupsFailure({super.message = 'Too many groups'});
}

/// The link or the invitation does not work (any more), whatever the reason.
class GroupLinkFailure extends Failure {
  const GroupLinkFailure({super.message = 'The link does not work'});
}

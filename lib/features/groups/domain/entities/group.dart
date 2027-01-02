import 'package:equatable/equatable.dart';

import '../../../goals/domain/entities/goal.dart';

/// What someone is in a group. The names are the ones the server stores, and
/// it checks every rule here again.
enum GroupRole {
  owner,
  admin,
  member;

  /// Name, tone, invitations and the link.
  bool get canManage => this != member;

  bool canRemove(GroupRole other) => switch (this) {
    owner => other != owner,
    admin => other == member,
    member => false,
  };

  /// Naming admins, handing the group over and deleting it.
  bool get isOwner => this == owner;

  static GroupRole fromWire(Object? wire) =>
      values.where((r) => r.name == wire).firstOrNull ?? member;
}

/// A group I am in (docs/specs/groups-goals/SPEC-groups.md).
class Group extends Equatable {
  const Group({
    required this.id,
    required this.name,
    required this.tone,
    required this.role,
    required this.people,
  });

  final String id;
  final String name;
  final GoalTone tone;

  /// Mine.
  final GroupRole role;

  /// How many people I know of: someone with a block between us is not in it.
  final int people;

  static const maxName = 40;
  static const maxPeople = 20;

  @override
  List<Object?> get props => [id, name, tone, role, people];
}

/// A friend asked me to join.
class GroupInvite extends Equatable {
  const GroupInvite({
    required this.id,
    required this.name,
    required this.tone,
    required this.people,
    required this.invitedBy,
  });

  /// The group's.
  final String id;
  final String name;
  final GoalTone tone;
  final int people;
  final String invitedBy;

  @override
  List<Object?> get props => [id, name, tone, people, invitedBy];
}

class MyGroups extends Equatable {
  const MyGroups({this.groups = const [], this.invites = const []});

  final List<Group> groups;
  final List<GroupInvite> invites;

  @override
  List<Object?> get props => [groups, invites];
}

class GroupMember extends Equatable {
  const GroupMember({
    required this.id,
    required this.role,
    this.username,
    this.displayName,
    this.avatarUrl,
    this.color,
    this.isMe = false,
    this.isFriend = false,
    this.blocked = false,
  });

  final String id;
  final GroupRole role;
  final String? username;
  final String? displayName;
  final String? avatarUrl;
  final String? color;
  final bool isMe;
  final bool isFriend;

  /// I blocked them: they come without a name, only to be taken out.
  final bool blocked;

  /// Best available name: display name, then @username.
  String get name {
    final display = displayName?.trim();
    if (display != null && display.isNotEmpty) return display;
    final user = username?.trim();
    return user == null || user.isEmpty ? '' : '@$user';
  }

  @override
  List<Object?> get props => [
    id,
    role,
    username,
    displayName,
    avatarUrl,
    color,
    isMe,
    isFriend,
    blocked,
  ];
}

/// A group with its people: the owner, then the admins, then the rest.
class GroupDetail extends Equatable {
  const GroupDetail({
    required this.group,
    required this.members,
    this.invited = const {},
    this.heir,
  });

  final Group group;
  final List<GroupMember> members;

  /// The friends already asked. Only for who manages the group.
  final Set<String> invited;

  /// Who takes over if I leave. Only for the owner, and null when it cannot
  /// be said.
  final String? heir;

  @override
  List<Object?> get props => [group, members, invited, heir];
}

/// What a link shows before joining.
class GroupPreview extends Equatable {
  const GroupPreview({
    required this.name,
    required this.tone,
    required this.people,
    required this.friends,
    this.mine,
  });

  final String name;
  final GoalTone tone;
  final int people;

  /// The names of my friends in it.
  final List<String> friends;

  /// The group's id when I am already in it.
  final String? mine;

  @override
  List<Object?> get props => [name, tone, people, friends, mine];
}

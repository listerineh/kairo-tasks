import '../../../goals/domain/entities/goal.dart';
import '../../domain/entities/group.dart';
import '../../domain/entities/group_link.dart';

typedef GroupJson = Map<String, dynamic>;

/// The server's answers to entities. A field that is not there, or from a
/// newer server, never breaks the list.
MyGroups myGroupsFrom(Object? raw) {
  final answer = _object(raw);
  return MyGroups(
    groups: [for (final row in _list(answer['groups'])) _group(row)],
    invites: [
      for (final row in _list(answer['invites']))
        GroupInvite(
          id: row['id'] as String,
          name: row['name'] as String,
          tone: _tone(row['tone']),
          people: _int(row['people']),
          invitedBy: row['invited_by'] as String? ?? '',
        ),
    ],
  );
}

GroupDetail groupDetailFrom(GroupJson raw, {required String me}) => GroupDetail(
  group: _group(raw),
  members: [
    for (final row in _list(raw['members']))
      GroupMember(
        id: row['id'] as String,
        role: GroupRole.fromWire(row['role']),
        username: row['username'] as String?,
        displayName: row['display_name'] as String?,
        avatarUrl: row['avatar_url'] as String?,
        color: row['color'] as String?,
        isMe: row['id'] == me,
        isFriend: row['friend'] == true,
        blocked: row['blocked'] == true,
      ),
  ],
  invited: {
    if (raw['invited'] case final List<dynamic> ids) ...ids.cast<String>(),
  },
  heir: raw['heir'] as String?,
);

GroupPreview groupPreviewFrom(GroupJson raw) => GroupPreview(
  name: raw['name'] as String,
  tone: _tone(raw['tone']),
  people: _int(raw['people']),
  friends: [
    if (raw['friends'] case final List<dynamic> names) ...names.cast<String>(),
  ],
  mine: raw['id'] as String?,
);

GroupLink groupLinkFrom(Object? raw) {
  final link = _object(raw);
  return GroupLink(
    code: link['code'] as String,
    expiresAt: DateTime.parse(link['expires_at'] as String).toLocal(),
  );
}

Group _group(GroupJson row) => Group(
  id: row['id'] as String,
  name: row['name'] as String,
  tone: _tone(row['tone']),
  role: GroupRole.fromWire(row['role']),
  people: _int(row['people']),
);

GoalTone _tone(Object? wire) =>
    GoalTone.values.where((t) => t.name == wire).firstOrNull ?? GoalTone.sage;

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

GroupJson _object(Object? raw) => Map<String, dynamic>.from(raw! as Map);

List<GroupJson> _list(Object? raw) => [
  if (raw is List)
    for (final row in raw) _object(row),
];

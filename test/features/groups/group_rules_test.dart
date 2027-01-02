import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/groups/domain/entities/group.dart';
import 'package:kairotasks/features/groups/domain/entities/group_link.dart';
import 'package:kairotasks/features/groups/presentation/pending_group_link.dart';

void main() {
  const code = '0123456789abcdef0123456789abcdef';

  group('what a role can do', () {
    test('the owner and the admins manage', () {
      expect(GroupRole.owner.canManage, isTrue);
      expect(GroupRole.admin.canManage, isTrue);
      expect(GroupRole.member.canManage, isFalse);
    });

    test('nobody takes out the owner, and an admin only takes out members', () {
      expect(GroupRole.owner.canRemove(GroupRole.admin), isTrue);
      expect(GroupRole.owner.canRemove(GroupRole.owner), isFalse);
      expect(GroupRole.admin.canRemove(GroupRole.member), isTrue);
      expect(GroupRole.admin.canRemove(GroupRole.admin), isFalse);
      expect(GroupRole.member.canRemove(GroupRole.member), isFalse);
    });

    test('a role from a newer server can do nothing', () {
      expect(GroupRole.fromWire('guest'), GroupRole.member);
    });
  });

  group('the code in what someone pastes', () {
    test('the link that the app shares', () {
      final link = GroupLink(code: code, expiresAt: DateTime(2027));
      expect('${link.uri}', 'https://listerineh.dev/kairo/g/$code');
      expect(GroupLink.codeIn('${link.uri}'), code);
    });

    test('with spaces, inside a message, or alone', () {
      expect(
        GroupLink.codeIn('  https://listerineh.dev/kairo/g/$code\n'),
        code,
      );
      expect(
        GroupLink.codeIn(
          'Entra a Casa: https://listerineh.dev/kairo/g/$code, te espero',
        ),
        code,
      );
      expect(GroupLink.codeIn(' $code '), code);
    });

    test('anything else has none', () {
      expect(GroupLink.codeIn(''), isNull);
      expect(GroupLink.codeIn('https://listerineh.dev/kairo'), isNull);
      expect(GroupLink.codeIn('/kairo/g/1234'), isNull);
      expect(GroupLink.codeIn('/kairo/g/${code}0'), isNull);
    });
  });

  group('a link that opens the app', () {
    final uri = Uri.parse('https://listerineh.dev/kairo/g/$code');
    late PendingGroupLink link;

    setUp(() {
      link = PendingGroupLink();
      addTearDown(link.dispose);
    });

    test('goes to Amigos, which takes it once', () {
      expect(link.redirect(uri, signedIn: true), '/social/friends');
      expect(
        link.redirect(Uri(path: '/social/friends'), signedIn: true),
        isNull,
      );
      expect(link.take(), code);
      expect(link.take(), isNull);
      expect(link.redirect(Uri(path: '/dashboard'), signedIn: true), isNull);
    });

    test('waits for the session', () {
      expect(link.redirect(uri, signedIn: false), isNull);
      expect(link.redirect(Uri(path: '/login'), signedIn: false), isNull);
      expect(
        link.redirect(Uri(path: '/dashboard'), signedIn: true),
        '/social/friends',
      );
      expect(link.value, code);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mv2/features/topic/application/reply_threading.dart';
import 'package:mv2/shared/models/models.dart';

V2Reply reply(
  int floor,
  String author, {
  List<String> mentions = const <String>[],
  int? mentionedFloor,
  int likes = 0,
}) {
  return V2Reply(
    id: 'r_$floor',
    floor: floor,
    author: V2User(username: author),
    content: '第 $floor 楼',
    contentHtml: '<p>第 $floor 楼</p>',
    createdAtLabel: '1 小时前',
    likes: likes,
    mentions: mentions,
    mentionedFloor: mentionedFloor,
  );
}

List<int> floors(List<Mv2ThreadedReply> nodes) =>
    nodes.map((node) => node.reply.floor).toList(growable: false);

List<int> depths(List<Mv2ThreadedReply> nodes) =>
    nodes.map((node) => node.depth).toList(growable: false);

void main() {
  test('keeps replies without mentions flat and in floor order', () {
    final threaded = mv2ThreadReplies(<V2Reply>[
      reply(3, 'c'),
      reply(1, 'a'),
      reply(2, 'b'),
    ]);

    expect(floors(threaded), <int>[1, 2, 3]);
    expect(depths(threaded), <int>[0, 0, 0]);
  });

  test('nests a mention under that member\'s nearest earlier reply', () {
    final threaded = mv2ThreadReplies(<V2Reply>[
      reply(1, 'alice'),
      reply(2, 'bob'),
      reply(3, 'carol', mentions: <String>['bob']),
      reply(4, 'dave'),
      reply(5, 'erin', mentions: <String>['carol']),
    ]);

    // carol answers bob's floor 2; erin answers carol's floor 3. A parent is
    // always followed by its descendants before the next top-level reply.
    expect(floors(threaded), <int>[1, 2, 3, 5, 4]);
    expect(depths(threaded), <int>[0, 0, 1, 2, 0]);
  });

  test('uses an explicit #floor before the recency heuristic', () {
    final threaded = mv2ThreadReplies(<V2Reply>[
      reply(1, 'alice'),
      reply(2, 'alice'),
      reply(3, 'bob', mentions: <String>['alice'], mentionedFloor: 1),
    ]);

    expect(floors(threaded), <int>[1, 3, 2]);
    expect(depths(threaded), <int>[0, 1, 0]);
  });

  test('falls back to recency when the #floor author does not match', () {
    final threaded = mv2ThreadReplies(<V2Reply>[
      reply(1, 'alice'),
      reply(2, 'carol'),
      reply(3, 'bob', mentions: <String>['alice'], mentionedFloor: 2),
    ]);

    // Floor 2 belongs to carol, so the reference is stale; alice's latest
    // earlier reply (floor 1) is still the best target.
    expect(floors(threaded), <int>[1, 3, 2]);
    expect(depths(threaded), <int>[0, 1, 0]);
  });

  test('keeps multi-person mentions and unknown members top-level', () {
    final threaded = mv2ThreadReplies(<V2Reply>[
      reply(1, 'alice'),
      reply(2, 'bob'),
      reply(3, 'carol', mentions: <String>['alice', 'bob']),
      reply(4, 'dave', mentions: <String>['nobody']),
    ]);

    expect(floors(threaded), <int>[1, 2, 3, 4]);
    expect(depths(threaded), <int>[0, 0, 0, 0]);
  });

  test('caps the nesting depth', () {
    final threaded = mv2ThreadReplies(<V2Reply>[
      reply(1, 'a'),
      reply(2, 'b', mentions: <String>['a']),
      reply(3, 'c', mentions: <String>['b']),
      reply(4, 'd', mentions: <String>['c']),
    ], maxDepth: 1);

    expect(depths(threaded), <int>[0, 1, 0, 1]);
    expect(floors(threaded), <int>[1, 2, 3, 4]);
  });

  test('sortSiblings reorders top-level replies but keeps threads intact', () {
    final threaded = mv2ThreadReplies(<V2Reply>[
      reply(1, 'alice', likes: 1),
      reply(2, 'bob', likes: 8),
      reply(3, 'carol', mentions: <String>['alice'], likes: 4),
      reply(4, 'dave', likes: 6),
    ], compareSiblings: (a, b) => b.likes.compareTo(a.likes));

    // Roots: bob (8), dave (6), alice (1); alice's child stays under her.
    expect(floors(threaded), <int>[2, 4, 1, 3]);
    expect(depths(threaded), <int>[0, 0, 0, 1]);
  });
}

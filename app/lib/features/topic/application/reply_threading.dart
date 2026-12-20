import 'package:flutter/foundation.dart';

import '../../../shared/models/models.dart';

/// One reply flattened into display order, with its 楼中楼 depth.
@immutable
class Mv2ThreadedReply {
  const Mv2ThreadedReply({required this.reply, required this.depth});

  final V2Reply reply;

  /// `0` for a top-level reply, `1` for a direct answer, and so on.
  final int depth;
}

/// Groups V2EX's flat reply list into 楼中楼 threads.
///
/// V2EX stores no parent id. A reply that starts with exactly one
/// `@member` mention answers that member's nearest earlier reply (or the
/// explicit `#12` floor our composer seeds). Replies with no mention, or
/// with several leading mentions, stay top-level. This is the same
/// best-effort inference used by V2EX web scripts — a reply that only
/// "addresses" a member without answering them can be nested by mistake.
///
/// The returned order is a depth-first walk: a parent is always followed by
/// its descendants before the next top-level reply. Siblings keep floor
/// order unless [compareSiblings] says otherwise (the 热度 sort).
List<Mv2ThreadedReply> mv2ThreadReplies(
  List<V2Reply> replies, {
  int maxDepth = 2,
  int Function(V2Reply a, V2Reply b)? compareSiblings,
}) {
  if (replies.isEmpty) return const <Mv2ThreadedReply>[];

  final ordered = List<V2Reply>.of(replies)
    ..sort((a, b) => a.floor.compareTo(b.floor));
  final count = ordered.length;

  // First occurrence wins; deleted replies can shift floors, so this stays a
  // best-effort lookup rather than an identity map.
  final indexByFloor = <int, int>{};
  for (var i = 0; i < count; i++) {
    indexByFloor.putIfAbsent(ordered[i].floor, () => i);
  }

  final depth = List<int>.filled(count, 0);
  final children = List<List<int>>.generate(count, (_) => <int>[]);
  final roots = <int>[];

  for (var i = 0; i < count; i++) {
    final reply = ordered[i];
    int? parent;

    if (reply.mentions.length == 1) {
      final username = reply.mentions.first;
      final explicitFloor = reply.mentionedFloor;
      if (explicitFloor != null) {
        final candidate = indexByFloor[explicitFloor];
        // The named member must actually own that floor; otherwise the `#N`
        // is stale (floors shift after deletions) and recency is safer.
        if (candidate != null &&
            candidate < i &&
            ordered[candidate].author.username == username) {
          parent = candidate;
        }
      }
      parent ??= _latestEarlierBy(ordered, i, username);
      if (parent != null && depth[parent] >= maxDepth) parent = null;
    }

    if (parent == null) {
      roots.add(i);
    } else {
      depth[i] = depth[parent] + 1;
      children[parent].add(i);
    }
  }

  int byFloor(int a, int b) => ordered[a].floor.compareTo(ordered[b].floor);
  void sortSiblings(List<int> indices) {
    if (compareSiblings == null) {
      indices.sort(byFloor);
      return;
    }
    indices.sort((a, b) {
      final byPreference = compareSiblings(ordered[a], ordered[b]);
      return byPreference != 0 ? byPreference : byFloor(a, b);
    });
  }

  sortSiblings(roots);
  for (final siblings in children) {
    sortSiblings(siblings);
  }

  final threaded = <Mv2ThreadedReply>[];
  void visit(int index) {
    threaded.add(Mv2ThreadedReply(reply: ordered[index], depth: depth[index]));
    for (final child in children[index]) {
      visit(child);
    }
  }

  for (final root in roots) {
    visit(root);
  }
  return threaded;
}

/// Index of the member's most recent reply before [before], or `null`.
int? _latestEarlierBy(List<V2Reply> replies, int before, String username) {
  for (var i = before - 1; i >= 0; i--) {
    if (replies[i].author.username == username) return i;
  }
  return null;
}

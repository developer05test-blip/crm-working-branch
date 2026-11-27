import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../ui/dialogs.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

List<Map<String, dynamic>> _maps(Object? raw) => raw is List
    ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

/// Company feed (RN "Post"): `api/kudos/post/*` on the iOS base URL.
class PostApi {
  PostApi(this.api, this.userId);
  final ApiClient api;
  final String userId;

  Future<List<Map<String, dynamic>>> posts() async {
    final json = await api.post('api/kudos/post/GetPosts', {}, ios: true);
    return _maps(json['Result']);
  }

  Future<List<Map<String, dynamic>>> comments(String postId) async {
    final json = await api.post(
      'api/kudos/post/GetCommentsByPostId?post_id=$postId',
      {},
      ios: true,
    );
    return _maps(json['Result']);
  }

  Future<List<Map<String, dynamic>>> likes(String postId) async {
    final json = await api.post(
      'api/kudos/post/GetLikesByPostId?post_id=$postId',
      {},
      ios: true,
    );
    return _maps(json['Result']);
  }

  Future<bool> addComment(String postId, String comment) async {
    final json = await api.post('api/kudos/post/SaveComment', {
      'post_id': postId,
      'comment': comment,
    }, ios: true);
    return json['StatusCode'] == 200;
  }

  Future<bool> setLike(String postId, bool like) async {
    final json = await api.post(
      'api/kudos/post/${like ? 'UpdateLike' : 'RemoveLike'}?post_id=$postId&user_id=$userId',
      {},
      ios: true,
    );
    return json['StatusCode'] == 200;
  }
}

final postApiProvider = Provider<PostApi>(
  (ref) => PostApi(ref.watch(apiProvider), ref.watch(sessionProvider)!.userId),
);

class PostScreen extends ConsumerStatefulWidget {
  const PostScreen({super.key});

  @override
  ConsumerState<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends ConsumerState<PostScreen> {
  late Future<List<Map<String, dynamic>>> _future = ref
      .read(postApiProvider)
      .posts();

  Future<void> _reload() async {
    setState(() => _future = ref.read(postApiProvider).posts());
    await _future.catchError((_) => <Map<String, dynamic>>[]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Posts'.tr, style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Text(
                snap.error is SessionExpired
                    ? 'Session expired. Please sign in again.'
                    : 'Could not load posts',
              ),
            );
          }
          final rows = snap.data ?? [];
          return RefreshIndicator(
            onRefresh: _reload,
            child: rows.isEmpty
                ? ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(40),
                        child: Center(
                          child: Text(
                            'No posts yet'.tr,
                            style: TextStyle(
                              color: Brand.ink.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: rows.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: _PostCard(post: rows[i]),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _PostCard extends ConsumerStatefulWidget {
  const _PostCard({required this.post});
  final Map<String, dynamic> post;

  @override
  ConsumerState<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<_PostCard> {
  late bool _liked =
      widget.post['post_liked'] == true || _s(widget.post['post_liked']) == '1';
  late int _likes = int.tryParse(_s(widget.post['likes_count'])) ?? 0;
  late int _comments = int.tryParse(_s(widget.post['comments_count'])) ?? 0;
  bool _more = false;
  int _page = 0;

  String get _id => _s(widget.post['id']);

  Future<void> _toggleLike() async {
    final next = !_liked;
    setState(() {
      _liked = next;
      _likes = (_likes + (next ? 1 : -1)).clamp(0, 1 << 30);
    });
    try {
      final ok = await ref.read(postApiProvider).setLike(_id, next);
      if (!ok) throw Exception('failed');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _liked = !next;
        _likes = (_likes + (next ? -1 : 1)).clamp(0, 1 << 30);
      });
      toast(context, 'Could not update like'.tr);
    }
  }

  void _showLikes() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Brand.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _LikesSheet(postId: _id),
  );

  Future<void> _showComments() async {
    final count = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _CommentsSheet(postId: _id, count: _comments),
    );
    if (count != null && mounted) setState(() => _comments = count);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final name = _s(p['created_for_name']);
    final desc = _s(p['post_description']);
    final long = desc.length > 200;
    final images = _maps(p['post_images']);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialAvatar(
                name,
                size: 42,
                imageUrl: _s(p['profile_image_path']),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Brand.ink,
                      ),
                    ),
                    if (_s(p['applicant_designation_name']).isNotEmpty ||
                        _s(p['ref_name']).isNotEmpty)
                      Text(
                        [
                          _s(p['applicant_designation_name']),
                          _s(p['ref_name']),
                        ].where((e) => e.isNotEmpty).join(' • '),
                        style: TextStyle(
                          fontSize: 12,
                          color: Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (desc.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: _more || !long
                          ? desc
                          : '${desc.substring(0, 200)} ',
                    ),
                    if (long)
                      WidgetSpan(
                        child: GestureDetector(
                          onTap: () => setState(() => _more = !_more),
                          child: Text(
                            _more ? ' view less' : ' view more ...',
                            style: TextStyle(
                              color: Brand.blue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (images.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 220,
                child: PageView.builder(
                  itemCount: images.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => Image.network(
                    _s(images[i]['image_url']),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    errorBuilder: (_, _, _) => Container(
                      color: Brand.fill,
                      alignment: Alignment.center,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
              ),
            ),
            if (images.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < images.length; i++)
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _page
                              ? Brand.violet
                              : const Color(0xFFD5DEE9),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          const Divider(height: 22),
          Row(
            children: [
              InkWell(
                onTap: _toggleLike,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 2,
                  ),
                  child: Icon(
                    _liked
                        ? Icons.thumb_up_alt_rounded
                        : Icons.thumb_up_alt_outlined,
                    size: 22,
                    color: _liked
                        ? Brand.blue
                        : Brand.ink.withValues(alpha: 0.6),
                  ),
                ),
              ),
              InkWell(
                onTap: _likes > 0 ? _showLikes : null,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    _likes > 0
                        ? '$_likes Like${_likes > 1 ? 's' : ''}'
                        : 'Like',
                    style: TextStyle(color: Brand.ink.withValues(alpha: 0.7)),
                  ),
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: _showComments,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    children: [
                      Icon(
                        _comments > 0
                            ? Icons.chat_rounded
                            : Icons.chat_outlined,
                        size: 20,
                        color: _comments > 0
                            ? Brand.blue
                            : Brand.ink.withValues(alpha: 0.6),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${_comments > 0 ? '$_comments ' : ''}Comment${_comments > 1 ? 's' : ''}',
                        style: TextStyle(
                          color: Brand.ink.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LikesSheet extends ConsumerWidget {
  const _LikesSheet({required this.postId});
  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
    height: MediaQuery.of(context).size.height * 0.6,
    child: Column(
      children: [
        const SizedBox(height: 14),
        Text(
          'Likes'.tr,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const Divider(),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: ref.read(postApiProvider).likes(postId),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final rows = snap.data ?? [];
              if (snap.hasError || rows.isEmpty) {
                return Center(
                  child: Text(
                    snap.hasError ? 'Could not load likes' : 'No likes yet',
                  ),
                );
              }
              return ListView.builder(
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final r = rows[i];
                  final when = DateTime.tryParse(_s(r['created_at']));
                  return ListTile(
                    leading: InitialAvatar(
                      _s(r['created_name']),
                      size: 40,
                      imageUrl: _s(r['profile_image_path']),
                    ),
                    title: Text(
                      _s(r['created_name']),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: when == null
                        ? null
                        : Text(DateFormat('dd MMM yyyy hh:mm a').format(when)),
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _CommentsSheet extends ConsumerStatefulWidget {
  const _CommentsSheet({required this.postId, required this.count});
  final String postId;
  final int count;

  @override
  ConsumerState<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<_CommentsSheet> {
  final _text = TextEditingController();
  List<Map<String, dynamic>>? _rows;
  bool _failed = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await ref.read(postApiProvider).comments(widget.postId);
      if (mounted) setState(() => _rows = r);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final ok = await ref.read(postApiProvider).addComment(widget.postId, t);
      if (!mounted) return;
      if (ok) {
        _text.clear();
        await _load();
      } else {
        toast(context, 'Could not add comment'.tr);
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not add comment'.tr);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, rows?.length ?? widget.count);
      },
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.65,
          child: Column(
            children: [
              const SizedBox(height: 14),
              Text(
                'Comments'.tr,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const Divider(),
              Expanded(
                child: _failed
                    ? Center(child: Text('Could not load comments'.tr))
                    : rows == null
                    ? const Center(child: CircularProgressIndicator())
                    : rows.isEmpty
                    ? Center(child: Text('No comments yet'.tr))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, i) => ListTile(
                          leading: InitialAvatar(
                            _s(rows[i]['created_name']),
                            size: 38,
                            imageUrl: _s(rows[i]['profile_image_path']),
                          ),
                          title: Text(
                            _s(rows[i]['created_name']),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(_s(rows[i]['comment'])),
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Add a comment...'.tr,
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    IconButton(
                      onPressed: _sending ? null : _send,
                      icon: Icon(Icons.send_rounded, color: Brand.violet),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

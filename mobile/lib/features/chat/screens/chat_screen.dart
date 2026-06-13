import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../contracts/screens/pdf_viewer_screen.dart';
import '../../../data/models/chat_group.dart';
import '../../../data/models/chat_message.dart';
import '../../../data/models/member.dart';
import '../../../data/providers/providers.dart';
import '../../../data/services/chat_socket.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/multi_select_dialog.dart';
import '../../auth/auth_controller.dart';
import 'chat_groups_screen.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String groupId;
  final String groupName;
  const ChatScreen({super.key, required this.groupId, required this.groupName});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _messages = <ChatMessage>[];
  final _ids = <String>{};
  List<ChatGroupMemberInfo> _members = [];
  final _typingNames = <String, String>{}; // userId -> display name
  final _typingTimers = <String, Timer>{};

  StreamSubscription<ChatMessage>? _msgSub;
  StreamSubscription<TypingEvent>? _typingSub;
  StreamSubscription<ReadEvent>? _readSub;
  StreamSubscription<PresenceEvent>? _presenceSub;
  Timer? _typingStopTimer;
  bool _typingSent = false;

  bool _loading = true;
  bool _error = false;
  bool _sending = false;

  String? _myId;

  @override
  void initState() {
    super.initState();
    _myId = ref.read(authControllerProvider).user?.id;
    final socket = ref.read(chatSocketProvider);
    socket.connect();
    socket.joinGroup(widget.groupId);
    socket.sendRead(widget.groupId);

    _msgSub = socket.messages.listen((m) {
      if (m.groupId == widget.groupId && mounted) {
        _addMessage(m);
        if (m.authorId != _myId) {
          socket.sendRead(widget.groupId);
          // A message from someone not in our member snapshot → refresh it so
          // delivery/seen ticks reflect the current members.
          if (!_members.any((mm) => mm.userId == m.authorId)) _refreshMembers();
        }
      }
    });
    _typingSub = socket.typingEvents.listen(_onTyping);
    _readSub = socket.readEvents.listen(_onRead);
    _presenceSub = socket.presenceEvents.listen(_onPresence);

    _load();
  }

  Future<void> _load() async {
    try {
      final repo = ref.read(chatRepositoryProvider);
      final msgs = await repo.messages(widget.groupId);
      final detail = await repo.getGroup(widget.groupId);
      for (final m in msgs) {
        _ids.add(m.id);
      }
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(msgs);
        _members = detail.members;
        _loading = false;
      });
      _scrollToBottom(animated: false);
      // Mark read, then refresh the list + tab badge so unread clears instantly.
      ref.read(chatRepositoryProvider).markRead(widget.groupId).then((_) {
        if (mounted) {
          ref.invalidate(chatGroupsProvider);
          ref.invalidate(chatSummaryProvider);
        }
      }).catchError((_) {});
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  void _onTyping(TypingEvent e) {
    if (e.groupId != widget.groupId || e.userId == _myId || !mounted) return;
    setState(() {
      if (e.typing) {
        _typingNames[e.userId] = e.name ?? '';
        _typingTimers[e.userId]?.cancel();
        _typingTimers[e.userId] = Timer(const Duration(seconds: 5), () {
          if (mounted) setState(() => _typingNames.remove(e.userId));
        });
      } else {
        _typingNames.remove(e.userId);
        _typingTimers[e.userId]?.cancel();
      }
    });
  }

  void _onRead(ReadEvent e) {
    if (e.groupId != widget.groupId || !mounted) return;
    if (!_members.any((m) => m.userId == e.userId)) {
      _refreshMembers();
      return;
    }
    setState(() {
      _members = _members
          .map((m) => m.userId == e.userId
              ? ChatGroupMemberInfo(
                  userId: m.userId,
                  isAdmin: m.isAdmin,
                  name: m.name,
                  photoUrl: m.photoUrl,
                  lastReadAt: e.lastReadAt,
                  lastSeenAt: m.lastSeenAt,
                  online: m.online,
                )
              : m)
          .toList();
    });
  }

  void _onPresence(PresenceEvent e) {
    if (!mounted) return;
    if (!_members.any((m) => m.userId == e.userId)) {
      _refreshMembers();
      return;
    }
    setState(() {
      _members = _members
          .map((m) => m.userId == e.userId
              ? ChatGroupMemberInfo(
                  userId: m.userId,
                  isAdmin: m.isAdmin,
                  name: m.name,
                  photoUrl: m.photoUrl,
                  lastReadAt: m.lastReadAt,
                  lastSeenAt: e.lastSeenAt ?? m.lastSeenAt,
                  online: e.online,
                )
              : m)
          .toList();
    });
  }

  // Re-fetch members (e.g. when a member is added after the screen opened) so
  // delivery/seen ticks reflect the current group.
  Future<void> _refreshMembers() async {
    try {
      final detail =
          await ref.read(chatRepositoryProvider).getGroup(widget.groupId);
      if (mounted) setState(() => _members = detail.members);
    } catch (_) {/* ignore */}
  }

  // Delivery status for a message I sent:
  // 0 = sent (✓), 1 = delivered/استلمها (✓✓ grey — a member is online),
  // 2 = seen/اتقرت (✓✓ blue — a member read past it).
  int _status(ChatMessage m) {
    final others = _members.where((mm) => mm.userId != _myId).toList();
    if (others.isEmpty) return 0;
    final seen = others.any(
        (mm) => mm.lastReadAt != null && !mm.lastReadAt!.isBefore(m.createdAt));
    if (seen) return 2;
    if (others.any((mm) => mm.online)) return 1;
    return 0;
  }

  void _addMessage(ChatMessage m) {
    if (_ids.contains(m.id)) return;
    _ids.add(m.id);
    setState(() => _messages.add(m));
    _scrollToBottom();
  }

  /// WhatsApp-style message info: who read the message (with time),
  /// who it reached, and who hasn't received it yet. The sheet listens to
  /// the socket itself so it updates in realtime while open.
  void _showMessageInfo(ChatMessage m) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _MessageInfoSheet(
        message: m,
        myId: _myId,
        initialMembers: _members,
      ),
    );
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      final max = _scrollCtrl.position.maxScrollExtent;
      if (animated) {
        _scrollCtrl.animateTo(max,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      } else {
        _scrollCtrl.jumpTo(max);
      }
    });
  }

  void _onTextChanged(String v) {
    final socket = ref.read(chatSocketProvider);
    if (!_typingSent) {
      _typingSent = true;
      socket.sendTyping(widget.groupId, true);
    }
    _typingStopTimer?.cancel();
    _typingStopTimer = Timer(const Duration(seconds: 3), () {
      _typingSent = false;
      socket.sendTyping(widget.groupId, false);
    });
  }

  Future<void> _send() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    _typingStopTimer?.cancel();
    if (_typingSent) {
      _typingSent = false;
      ref.read(chatSocketProvider).sendTyping(widget.groupId, false);
    }
    setState(() => _sending = true);
    _textCtrl.clear();
    try {
      final msg = await ref
          .read(chatRepositoryProvider)
          .sendMessage(widget.groupId, body: text);
      _addMessage(msg);
    } catch (e) {
      if (mounted) {
        AppSnackbar.error(context, 'فشل إرسال الرسالة');
        _textCtrl.text = text;
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showAttachOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading:
                  const Icon(Icons.photo_library, color: AppColors.primary),
              title: const Text('صورة من المعرض'),
              onTap: () {
                Navigator.pop(context);
                _pickAndSend(isPdf: false, source: ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.primary),
              title: const Text('التقاط صورة'),
              onTap: () {
                Navigator.pop(context);
                _pickAndSend(isPdf: false, source: ImageSource.camera);
              },
            ),
            ListTile(
              leading:
                  const Icon(Icons.picture_as_pdf, color: AppColors.primary),
              title: const Text('ملف PDF'),
              onTap: () {
                Navigator.pop(context);
                _pickAndSend(isPdf: true);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndSend({required bool isPdf, ImageSource? source}) async {
    String? path;
    try {
      if (isPdf) {
        final result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
          withData: false,
        );
        path = (result != null && result.files.isNotEmpty)
            ? result.files.first.path
            : null;
      } else {
        final picked = await ImagePicker().pickImage(
          source: source!,
          imageQuality: 80,
          maxWidth: 1600,
        );
        path = picked?.path;
      }
    } catch (_) {
      path = null;
    }
    if (path == null || !mounted) return;

    setState(() => _sending = true);
    try {
      final repo = ref.read(chatRepositoryProvider);
      final up = await repo.uploadAttachment(path, isPdf: isPdf);
      final msg = await repo.sendMessage(
        widget.groupId,
        attachmentUrl: up['url'],
        attachmentType: up['type'],
        attachmentName: up['name'],
      );
      _addMessage(msg);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'فشل إرسال المرفق');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _subtitle() {
    if (_typingNames.isNotEmpty) {
      final names =
          _typingNames.values.where((n) => n.trim().isNotEmpty).toList();
      if (names.length == 1) return '${names.first} يكتب...';
      if (names.length > 1) return 'عدة أشخاص يكتبون...';
      return 'يكتب...';
    }
    final onlineOthers =
        _members.where((m) => m.userId != _myId && m.online).length;
    if (onlineOthers > 0) return '$onlineOthers متصل الآن';
    if (_members.isNotEmpty) return '${_members.length} عضو';
    return '';
  }

  void _openInfo() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _GroupInfoSheet(groupId: widget.groupId),
    );
  }

  @override
  void dispose() {
    _typingStopTimer?.cancel();
    for (final t in _typingTimers.values) {
      t.cancel();
    }
    if (_typingSent) {
      ref.read(chatSocketProvider).sendTyping(widget.groupId, false);
    }
    _msgSub?.cancel();
    _typingSub?.cancel();
    _readSub?.cancel();
    _presenceSub?.cancel();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(widget.groupName,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Text(
              _subtitle(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.onBrand.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
              icon: const Icon(Icons.info_outline), onPressed: _openInfo),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildBody()),
          _InputBar(
            controller: _textCtrl,
            sending: _sending,
            onSend: _send,
            onChanged: _onTextChanged,
            onAttach: _showAttachOptions,
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off,
                size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = false;
                });
                _load();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }
    if (_messages.isEmpty) {
      return const Center(
        child: Text('ابدأ المحادثة 👋',
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      itemCount: _messages.length,
      itemBuilder: (_, i) {
        final m = _messages[i];
        final mine = m.authorId == _myId;
        final prev = i > 0 ? _messages[i - 1] : null;
        final showAuthor =
            !mine && (prev == null || prev.authorId != m.authorId);
        return _MessageBubble(
          message: m,
          mine: mine,
          showAuthor: showAuthor,
          status: mine ? _status(m) : 0,
          onInfo: mine ? () => _showMessageInfo(m) : null,
        );
      },
    );
  }
}

class _MessageBubble extends ConsumerWidget {
  final ChatMessage message;
  final bool mine;
  final bool showAuthor;
  final int status; // 0 sent, 1 delivered, 2 seen
  // Opens message info (read receipts) — swipe or long-press on my messages.
  final VoidCallback? onInfo;
  const _MessageBubble({
    required this.message,
    required this.mine,
    required this.showAuthor,
    required this.status,
    this.onInfo,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bg = mine ? AppColors.primary : const Color(0xFFE6EFEC);
    final fg = mine ? Colors.white : AppColors.textPrimary;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: GestureDetector(
        onLongPress: onInfo,
        onHorizontalDragEnd: onInfo == null
            ? null
            : (d) {
                if ((d.primaryVelocity ?? 0).abs() > 150) onInfo!();
              },
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.76,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4),
              bottomRight: Radius.circular(mine ? 4 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showAuthor)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    message.authorName,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              if (message.hasAttachment)
                Padding(
                  padding:
                      EdgeInsets.only(bottom: message.body.isNotEmpty ? 6 : 2),
                  child: message.isImage
                      ? _ChatImage(url: message.attachmentUrl!)
                      : _PdfChip(message: message, mine: mine),
                ),
              if (message.body.isNotEmpty)
                Text(message.body,
                    style: TextStyle(color: fg, fontSize: 14.5, height: 1.3)),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    DateFormat('h:mm a').format(message.createdAt),
                    style: TextStyle(
                      fontSize: 9.5,
                      color: mine ? Colors.white70 : AppColors.textSecondary,
                    ),
                  ),
                  if (mine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      status == 0 ? Icons.done : Icons.done_all,
                      size: 14,
                      color: status == 2
                          ? const Color(0xFF4FC3F7)
                          : Colors.white70,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Inline chat image (protected /api/files needs the auth header). Tap to zoom.
class _ChatImage extends ConsumerWidget {
  final String url;
  const _ChatImage({required this.url});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fullUrl =
        url.startsWith('http') ? url : '${ApiConstants.baseUrl}$url';
    return FutureBuilder<String?>(
      future: ref.read(tokenStorageProvider).getAccess(),
      builder: (ctx, snap) {
        // Wait for the token before building the image, otherwise the first
        // request goes out without auth (401) and the failure gets cached.
        if (snap.connectionState != ConnectionState.done) {
          return Container(
            width: 200,
            height: 150,
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(10),
            ),
            child:
                const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final headers = snap.data != null
            ? {'Authorization': 'Bearer ${snap.data}'}
            : <String, String>{};
        return GestureDetector(
          onTap: () => showDialog(
            context: ctx,
            builder: (_) => Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(12),
              child: InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: fullUrl,
                  httpHeaders: headers,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImage(
              imageUrl: fullUrl,
              httpHeaders: headers,
              width: 200,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                width: 200,
                height: 150,
                color: Colors.black12,
                child: const Center(
                    child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              errorWidget: (_, __, ___) => Container(
                width: 200,
                height: 150,
                color: Colors.black12,
                child: const Icon(Icons.broken_image),
              ),
            ),
          ),
        );
      },
    );
  }
}

// PDF attachment chip — opens the existing PDF viewer (downloads with auth).
class _PdfChip extends StatelessWidget {
  final ChatMessage message;
  final bool mine;
  const _PdfChip({required this.message, required this.mine});

  @override
  Widget build(BuildContext context) {
    final fg = mine ? Colors.white : AppColors.textPrimary;
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfViewerScreen(
            fileUrl: message.attachmentUrl!,
            title: message.attachmentName ?? 'ملف PDF',
          ),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color:
              (mine ? Colors.white : AppColors.primary).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.picture_as_pdf,
                color: mine ? Colors.white : AppColors.danger, size: 26),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                message.attachmentName ?? 'ملف PDF',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: fg, fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  final ValueChanged<String> onChanged;
  final VoidCallback onAttach;
  const _InputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
    required this.onChanged,
    required this.onAttach,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.attach_file, color: AppColors.primary),
              onPressed: sending ? null : onAttach,
            ),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'اكتب رسالة...',
                  filled: true,
                  fillColor: const Color(0xFFF0F5F3),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: AppColors.primary,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: sending ? null : onSend,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: sending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.2, color: Colors.white),
                        )
                      : const Icon(Icons.send, color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Bottom sheet showing group members with presence; admins can add/remove.
class _GroupInfoSheet extends ConsumerStatefulWidget {
  final String groupId;
  const _GroupInfoSheet({required this.groupId});

  @override
  ConsumerState<_GroupInfoSheet> createState() => _GroupInfoSheetState();
}

class _GroupInfoSheetState extends ConsumerState<_GroupInfoSheet> {
  bool _busy = false;

  String _lastSeenLabel(ChatGroupMemberInfo m) {
    if (m.online) return 'متصل الآن';
    if (m.lastSeenAt == null) return '';
    final d = m.lastSeenAt!;
    final now = DateTime.now();
    final sameDay =
        d.year == now.year && d.month == now.month && d.day == now.day;
    return sameDay
        ? 'آخر ظهور ${DateFormat('h:mm a').format(d)}'
        : 'آخر ظهور ${DateFormat('d/M h:mm a').format(d)}';
  }

  Future<void> _addMembers() async {
    setState(() => _busy = true);
    try {
      final repo = ref.read(membersRepositoryProvider);
      final all = <Member>[];
      var page = 1;
      while (true) {
        final res = await repo.list(page: page, limit: 100);
        all.addAll(res.items);
        if (!res.hasMore || page >= 50) break;
        page++;
      }
      if (!mounted) return;
      setState(() => _busy = false);
      final picked = await showDialog<List<Member>>(
        context: context,
        builder: (_) => MultiSelectDialog<Member>(
          title: 'إضافة أعضاء',
          items: all,
          id: (m) => m.id,
          label: (m) => m.fullNameAr,
          subtitle: (m) => m.judicialRank,
        ),
      );
      if (picked != null && picked.isNotEmpty) {
        await ref
            .read(chatRepositoryProvider)
            .addMembers(widget.groupId, picked.map((m) => m.id).toList());
        ref.invalidate(chatGroupDetailProvider(widget.groupId));
        ref.invalidate(chatGroupsProvider);
        if (mounted) AppSnackbar.success(context, 'تمت الإضافة');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        AppSnackbar.error(context, 'فشل');
      }
    }
  }

  Future<void> _remove(String userId) async {
    try {
      await ref
          .read(chatRepositoryProvider)
          .removeMember(widget.groupId, userId);
      ref.invalidate(chatGroupDetailProvider(widget.groupId));
      ref.invalidate(chatGroupsProvider);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'فشل');
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(chatGroupDetailProvider(widget.groupId));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (_, scrollCtrl) => detailAsync.when(
        loading: () => const Center(
          child: Padding(
              padding: EdgeInsets.all(40), child: CircularProgressIndicator()),
        ),
        error: (_, __) => const Center(
          child: Padding(
              padding: EdgeInsets.all(40), child: Text('تعذّر التحميل')),
        ),
        data: (detail) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      detail.name,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (detail.isGroupAdmin)
                    TextButton.icon(
                      onPressed: _busy ? null : _addMembers,
                      icon: const Icon(Icons.person_add, size: 18),
                      label: const Text('إضافة'),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: detail.members.length,
                itemBuilder: (_, i) {
                  final m = detail.members[i];
                  final status = _lastSeenLabel(m);
                  return ListTile(
                    leading: Stack(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.primary,
                          child: Text(
                            m.name.isNotEmpty ? m.name[0] : '?',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        if (m.online)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 13,
                              height: 13,
                              decoration: BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2),
                              ),
                            ),
                          ),
                      ],
                    ),
                    title: Text(m.name,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      m.isAdmin ? 'مشرف' : status,
                      style: TextStyle(
                        fontSize: 12,
                        color: m.online
                            ? AppColors.success
                            : AppColors.textSecondary,
                      ),
                    ),
                    trailing: detail.isGroupAdmin && !m.isAdmin
                        ? IconButton(
                            icon: const Icon(Icons.remove_circle_outline,
                                color: AppColors.danger),
                            onPressed: () => _remove(m.userId),
                          )
                        : null,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final chatGroupDetailProvider = FutureProvider.autoDispose
    .family((ref, String id) => ref.read(chatRepositoryProvider).getGroup(id));

/// Bottom sheet with read receipts for one message ("معلومات الرسالة").
/// Subscribes to the socket's read/presence streams itself, so the lists
/// update in realtime while the sheet is open.
class _MessageInfoSheet extends ConsumerStatefulWidget {
  final ChatMessage message;
  final String? myId;
  final List<ChatGroupMemberInfo> initialMembers;
  const _MessageInfoSheet({
    required this.message,
    required this.myId,
    required this.initialMembers,
  });

  @override
  ConsumerState<_MessageInfoSheet> createState() => _MessageInfoSheetState();
}

class _MessageInfoSheetState extends ConsumerState<_MessageInfoSheet> {
  late List<ChatGroupMemberInfo> _members = widget.initialMembers;
  StreamSubscription<ReadEvent>? _readSub;
  StreamSubscription<PresenceEvent>? _presenceSub;

  @override
  void initState() {
    super.initState();
    final socket = ref.read(chatSocketProvider);
    _readSub = socket.readEvents.listen((e) {
      if (e.groupId != widget.message.groupId || !mounted) return;
      setState(() {
        _members = _members
            .map((m) => m.userId == e.userId
                ? ChatGroupMemberInfo(
                    userId: m.userId,
                    isAdmin: m.isAdmin,
                    name: m.name,
                    photoUrl: m.photoUrl,
                    lastReadAt: e.lastReadAt,
                    lastSeenAt: m.lastSeenAt,
                    online: m.online,
                  )
                : m)
            .toList();
      });
    });
    _presenceSub = socket.presenceEvents.listen((e) {
      if (!mounted) return;
      setState(() {
        _members = _members
            .map((m) => m.userId == e.userId
                ? ChatGroupMemberInfo(
                    userId: m.userId,
                    isAdmin: m.isAdmin,
                    name: m.name,
                    photoUrl: m.photoUrl,
                    lastReadAt: m.lastReadAt,
                    lastSeenAt: e.lastSeenAt ?? m.lastSeenAt,
                    online: e.online,
                  )
                : m)
            .toList();
      });
    });
  }

  @override
  void dispose() {
    _readSub?.cancel();
    _presenceSub?.cancel();
    super.dispose();
  }

  String _readTimeLabel(DateTime t) {
    final now = DateTime.now();
    final sameDay =
        t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay
        ? DateFormat('h:mm a').format(t)
        : DateFormat('d/M — h:mm a').format(t);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    final others =
        _members.where((mm) => mm.userId != widget.myId).toList();
    final readBy = others
        .where((mm) =>
            mm.lastReadAt != null && !mm.lastReadAt!.isBefore(m.createdAt))
        .toList()
      ..sort((a, b) => b.lastReadAt!.compareTo(a.lastReadAt!));
    final readIds = readBy.map((e) => e.userId).toSet();
    // Reached: was online (or seen online) after the message was sent
    // but hasn't opened the chat yet.
    final delivered = others
        .where((mm) =>
            !readIds.contains(mm.userId) &&
            (mm.online ||
                (mm.lastSeenAt != null &&
                    !mm.lastSeenAt!.isBefore(m.createdAt))))
        .toList();
    final deliveredIds = delivered.map((e) => e.userId).toSet();
    final pending = others
        .where((mm) =>
            !readIds.contains(mm.userId) && !deliveredIds.contains(mm.userId))
        .toList();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.65,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'معلومات الرسالة',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            // Small preview of the message
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  m.body.isNotEmpty
                      ? m.body
                      : (m.isImage ? '📷 صورة' : '📄 ملف PDF'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                children: [
                  _infoSection(
                    icon: Icons.done_all,
                    iconColor: const Color(0xFF4FC3F7),
                    title: 'قرأها',
                    count: readBy.length,
                    rows: [
                      for (final mm in readBy)
                        _infoRow(mm.name, _readTimeLabel(mm.lastReadAt!)),
                    ],
                  ),
                  if (delivered.isNotEmpty)
                    _infoSection(
                      icon: Icons.done_all,
                      iconColor: AppColors.textSecondary,
                      title: 'وصلت إلى',
                      count: delivered.length,
                      rows: [
                        for (final mm in delivered) _infoRow(mm.name, null),
                      ],
                    ),
                  if (pending.isNotEmpty)
                    _infoSection(
                      icon: Icons.done,
                      iconColor: AppColors.textSecondary,
                      title: 'لم تصل بعد',
                      count: pending.length,
                      rows: [
                        for (final mm in pending) _infoRow(mm.name, null),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoSection({
    required IconData icon,
    required Color iconColor,
    required String title,
    required int count,
    required List<Widget> rows,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Row(
            children: [
              Icon(icon, size: 17, color: iconColor),
              const SizedBox(width: 7),
              Text(
                '$title ($count)',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'لا أحد بعد',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          )
        else
          ...rows,
      ],
    );
  }

  Widget _infoRow(String name, String? time) {
    final initial = name.trim().isNotEmpty ? name.trim()[0] : '؟';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (time != null)
            Text(
              time,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}

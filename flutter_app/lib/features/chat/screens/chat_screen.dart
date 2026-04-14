import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/api/api_client.dart';
import '../../../core/theme/app_theme.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> chat;
  const ChatScreen({super.key, required this.chat});
  @override
  ConsumerState<ChatScreen> createState() => _State();
}

class _State extends ConsumerState<ChatScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focus = FocusNode();
  Map<String, dynamic>? _replyTo;
  Timer? _typingTimer;
  bool _isTyping = false;
  bool _sending = false;
  bool _showEmoji = false;

  String get _chatId => widget.chat['id'];
  bool get _isChannel => widget.chat['type'] == 'channel';

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels <= 150) {
        ref.read(messagesProvider(_chatId).notifier).loadMore();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollBottom());
  }

  @override
  void dispose() {
    _inputCtrl.dispose(); _scrollCtrl.dispose();
    _focus.dispose(); _typingTimer?.cancel();
    super.dispose();
  }

  void _scrollBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  void _onTextChanged(String v) {
    if (!_isTyping && v.isNotEmpty) { _isTyping = true; SocketService.instance.startTyping(_chatId); }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 3), () { _isTyping = false; SocketService.instance.stopTyping(_chatId); });
    setState(() {});
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() { _sending = true; });
    _inputCtrl.clear();
    _typingTimer?.cancel(); _isTyping = false;
    SocketService.instance.stopTyping(_chatId);
    final reply = _replyTo;
    setState(() { _replyTo = null; });
    SocketService.instance.sendMessage(chatId: _chatId, text: text, replyToId: reply?['id'],
      onAck: (_) { setState(() => _sending = false); _scrollBottom(); });
    setState(() => _sending = false);
    _scrollBottom();
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x == null) return;
    try {
      final file = await ApiClient.instance.uploadFile(x.path);
      SocketService.instance.sendMessage(chatId: _chatId, type: 'image', mediaUrl: file['url']);
      _scrollBottom();
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e'))); }
  }

  @override
  Widget build(BuildContext context) {
    final msgs = ref.watch(messagesProvider(_chatId));
    final typing = ref.watch(typingProvider(_chatId));
    final me = ref.watch(meProvider);

    return Scaffold(
      backgroundColor: AppColors.darkBg,
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.pop(context)),
        title: _AppBarTitle(chat: widget.chat, typing: typing),
        actions: [
          if (!_isChannel) IconButton(icon: const Icon(Icons.call_outlined), onPressed: () => _call(false)),
          if (!_isChannel) IconButton(icon: const Icon(Icons.videocam_outlined), onPressed: () => _call(true)),
          IconButton(icon: const Icon(Icons.more_vert_rounded), onPressed: _showMenu),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: GestureDetector(
            onTap: () { _focus.unfocus(); setState(() => _showEmoji = false); },
            child: msgs.isEmpty
              ? const Center(child: Text('Нет сообщений', style: TextStyle(color: AppColors.darkText2)))
              : ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  itemCount: msgs.length,
                  itemBuilder: (ctx, i) {
                    final msg = msgs[i];
                    final prev = i > 0 ? msgs[i-1] : null;
                    final showDate = prev == null || !_sameDay(prev['created_at'], msg['created_at']);
                    final isOut = msg['sender_id'] == me?['id'];
                    return Column(children: [
                      if (showDate) _DateDiv(msg['created_at']),
                      _Bubble(msg: msg, isOut: isOut, chat: widget.chat,
                        onReply: () => setState(() => _replyTo = msg),
                        onDelete: () => SocketService.instance.deleteMessage(msg['id'], forAll: isOut),
                        onCopy: () { if (msg['text'] != null) Clipboard.setData(ClipboardData(text: msg['text'])); },
                        onReact: (e) => SocketService.instance.addReaction(msg['id'], e)),
                    ]);
                  }),
          ),
        ),
        if (typing.isNotEmpty) _TypingRow(),
        if (_replyTo != null) _ReplyBar(msg: _replyTo!, onCancel: () => setState(() => _replyTo = null)),
        if (!_isChannel) _InputBar(
          ctrl: _inputCtrl, focus: _focus, sending: _sending,
          onChanged: _onTextChanged, onSend: _send,
          onAttach: _showAttach, onEmoji: () { _focus.unfocus(); setState(() => _showEmoji = !_showEmoji); },
          showEmoji: _showEmoji),
      ]),
    );
  }

  void _call(bool video) {
    final peerId = widget.chat['peer_id'];
    if (peerId == null) return;
    SocketService.instance.initiateCall(targetUserId: peerId, type: video ? 'video' : 'audio', chatId: _chatId);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(video ? 'Видеозвонок...' : 'Звонок...')));
  }

  void _showAttach() => showModalBottomSheet(
    context: context, backgroundColor: AppColors.darkBg2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => SafeArea(child: Wrap(children: [
      ListTile(leading: const Icon(Icons.photo_library_rounded, color: AppColors.darkAccentLt),
        title: const Text('Галерея', style: TextStyle(color: Colors.white)),
        onTap: () { Navigator.pop(context); _pickImage(); }),
      ListTile(leading: const Icon(Icons.camera_alt_rounded, color: AppColors.darkAccentLt),
        title: const Text('Камера', style: TextStyle(color: Colors.white)),
        onTap: () async {
          Navigator.pop(context);
          final x = await ImagePicker().pickImage(source: ImageSource.camera);
          if (x == null) return;
          final file = await ApiClient.instance.uploadFile(x.path);
          SocketService.instance.sendMessage(chatId: _chatId, type: 'image', mediaUrl: file['url']);
          _scrollBottom();
        }),
    ])),
  );

  void _showMenu() => showModalBottomSheet(
    context: context, backgroundColor: AppColors.darkBg2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => SafeArea(child: Wrap(children: [
      ListTile(leading: const Icon(Icons.notifications_off_outlined, color: AppColors.darkAccentLt),
        title: const Text('Отключить уведомления', style: TextStyle(color: Colors.white)),
        onTap: () => Navigator.pop(context)),
      ListTile(leading: const Icon(Icons.exit_to_app_rounded, color: Colors.redAccent),
        title: const Text('Покинуть чат', style: TextStyle(color: Colors.redAccent)),
        onTap: () async {
          Navigator.pop(context);
          await ApiClient.instance.leaveChat(_chatId);
          if (mounted) Navigator.pop(context);
        }),
    ])),
  );

  bool _sameDay(String? a, String? b) {
    final da = DateTime.tryParse(a ?? ''); final db = DateTime.tryParse(b ?? '');
    if (da == null || db == null) return false;
    return da.year == db.year && da.month == db.month && da.day == db.day;
  }
}

class _AppBarTitle extends StatelessWidget {
  final Map<String, dynamic> chat;
  final Set<String> typing;
  const _AppBarTitle({required this.chat, required this.typing});

  @override
  Widget build(BuildContext context) {
    final name = chat['display_name'] ?? chat['name'] ?? 'Чат';
    final avatar = chat['display_avatar'];
    final colors = [0xFFE17055, 0xFF6C5CE7, 0xFF00B894, 0xFFFD79A8, 0xFF0984E3];
    final color = Color(colors[name.hashCode.abs() % colors.length]);
    return Row(children: [
      CircleAvatar(radius: 18, backgroundColor: color,
        backgroundImage: avatar != null ? CachedNetworkImageProvider(ApiClient.mediaUrl(avatar)) : null,
        child: avatar == null ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)) : null),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
        Text(typing.isNotEmpty ? 'печатает...' : chat['type'] == 'channel' ? 'канал' : 'был(а) недавно',
          style: const TextStyle(color: AppColors.darkAccentLt, fontSize: 12)),
      ])),
    ]);
  }
}

class _Bubble extends StatelessWidget {
  final Map<String, dynamic> msg;
  final bool isOut;
  final Map<String, dynamic> chat;
  final VoidCallback onReply, onDelete, onCopy;
  final Function(String) onReact;
  const _Bubble({required this.msg, required this.isOut, required this.chat,
    required this.onReply, required this.onDelete, required this.onCopy, required this.onReact});

  @override
  Widget build(BuildContext context) {
    final deleted = msg['is_deleted'] == true;
    return GestureDetector(
      onLongPress: () => _ctx(context),
      child: Align(
        alignment: isOut ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          child: Container(
            margin: EdgeInsets.only(top: 1, bottom: 1, left: isOut ? 48 : 0, right: isOut ? 0 : 48),
            decoration: BoxDecoration(
              color: isOut ? AppColors.darkMsgOut : AppColors.darkMsgIn,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isOut ? 16 : 4), bottomRight: Radius.circular(isOut ? 4 : 16))),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (!isOut && chat['type'] == 'group' && msg['sender_name'] != null)
                Text(msg['sender_name'], style: const TextStyle(color: AppColors.darkAccentLt, fontSize: 12, fontWeight: FontWeight.w600)),
              if (msg['reply_to_id'] != null && msg['reply_text'] != null)
                Container(margin: const EdgeInsets.only(bottom: 4), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(8),
                    border: const Border(left: BorderSide(color: AppColors.darkAccentLt, width: 3))),
                  child: Text(msg['reply_text'], maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.darkText2, fontSize: 12))),
              if (deleted)
                const Text('Сообщение удалено', style: TextStyle(color: AppColors.darkText2, fontStyle: FontStyle.italic, fontSize: 14))
              else
                _content(context),
              Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
                if (msg['is_edited'] == true) const Text('ред. ', style: TextStyle(fontSize: 10, color: AppColors.darkText2)),
                Text(_time(), style: const TextStyle(fontSize: 11, color: AppColors.darkText2)),
                if (isOut) ...[
                  const SizedBox(width: 3),
                  Icon(Icons.done_all_rounded, size: 14, color: msg['is_read'] == true ? AppColors.darkAccentLt : AppColors.darkText2),
                ],
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final type = msg['type'] ?? 'text';
    if (type == 'image' && msg['media_url'] != null) {
      return ClipRRect(borderRadius: BorderRadius.circular(8),
        child: CachedNetworkImage(imageUrl: ApiClient.mediaUrl(msg['media_url']),
          placeholder: (_, __) => const SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
          errorWidget: (_, __, ___) => const Icon(Icons.broken_image_rounded, color: Colors.grey)));
    }
    if (type == 'file') return Row(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.attach_file_rounded, color: AppColors.darkAccentLt, size: 22),
      const SizedBox(width: 6),
      Flexible(child: Text(msg['file_name'] ?? 'Файл', style: const TextStyle(color: Colors.white, fontSize: 14))),
    ]);
    return Text(msg['text'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4));
  }

  String _time() {
    final s = msg['created_at'];
    final dt = DateTime.tryParse(s ?? '');
    if (dt == null) return '';
    return DateFormat('HH:mm').format(dt.toLocal());
  }

  void _ctx(BuildContext context) => showModalBottomSheet(
    context: context, backgroundColor: AppColors.darkBg2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: ['👍','❤️','😂','😮','😢','🔥'].map((e) => GestureDetector(
            onTap: () { Navigator.pop(context); onReact(e); },
            child: Text(e, style: const TextStyle(fontSize: 28)))).toList())),
      const Divider(height: 1, color: AppColors.darkBg3),
      ListTile(leading: const Icon(Icons.reply_rounded, color: AppColors.darkAccentLt),
        title: const Text('Ответить', style: TextStyle(color: Colors.white)),
        onTap: () { Navigator.pop(context); onReply(); }),
      if (msg['text'] != null) ListTile(leading: const Icon(Icons.copy_rounded, color: AppColors.darkAccentLt),
        title: const Text('Копировать', style: TextStyle(color: Colors.white)),
        onTap: () { Navigator.pop(context); onCopy(); }),
      if (isOut) ListTile(leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
        title: const Text('Удалить', style: TextStyle(color: Colors.redAccent)),
        onTap: () { Navigator.pop(context); onDelete(); }),
    ])),
  );
}

class _InputBar extends StatelessWidget {
  final TextEditingController ctrl;
  final FocusNode focus;
  final bool sending, showEmoji;
  final Function(String) onChanged;
  final VoidCallback onSend, onAttach, onEmoji;
  const _InputBar({required this.ctrl, required this.focus, required this.sending,
    required this.showEmoji, required this.onChanged, required this.onSend,
    required this.onAttach, required this.onEmoji});

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.darkBg2,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      IconButton(icon: Icon(showEmoji ? Icons.keyboard_rounded : Icons.emoji_emotions_outlined,
        color: AppColors.darkText2), onPressed: onEmoji),
      Expanded(child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 120),
        child: TextField(controller: ctrl, focusNode: focus, minLines: 1, maxLines: 5,
          onChanged: onChanged,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: const InputDecoration(hintText: 'Сообщение...', hintStyle: TextStyle(color: AppColors.darkText2),
            border: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 8))))),
      IconButton(icon: const Icon(Icons.attach_file_rounded, color: AppColors.darkText2), onPressed: onAttach),
      AnimatedSwitcher(duration: const Duration(milliseconds: 200),
        child: ctrl.text.trim().isEmpty
          ? const Icon(Icons.mic_rounded, color: AppColors.darkAccentLt, size: 28, key: ValueKey('mic'))
          : GestureDetector(key: const ValueKey('send'), onTap: onSend,
              child: Container(width: 42, height: 42,
                decoration: const BoxDecoration(color: AppColors.darkAccent, shape: BoxShape.circle),
                child: sending
                  ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded, color: Colors.white, size: 20)))),
    ]),
  );
}

class _DateDiv extends StatelessWidget {
  final String? dateStr;
  const _DateDiv(this.dateStr);
  @override
  Widget build(BuildContext context) {
    final dt = DateTime.tryParse(dateStr ?? '')?.toLocal();
    String text = 'Сегодня';
    if (dt != null) {
      final now = DateTime.now();
      if (now.day == dt.day && now.month == dt.month && now.year == dt.year) text = 'Сегодня';
      else if (now.subtract(const Duration(days: 1)).day == dt.day) text = 'Вчера';
      else text = DateFormat('d MMMM yyyy', 'ru').format(dt);
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(color: AppColors.darkText2, fontSize: 12)))));
  }
}

class _TypingRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.darkBg2,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: const Row(children: [
      SizedBox(width: 20, height: 12, child: _Dots()),
      SizedBox(width: 8),
      Text('печатает...', style: TextStyle(color: AppColors.darkAccentLt, fontSize: 12)),
    ]),
  );
}

class _Dots extends StatefulWidget {
  const _Dots();
  @override
  State<_Dots> createState() => _DotsState();
}
class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late AnimationController _c;
  @override
  void initState() { super.initState(); _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(); }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (_, __) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: List.generate(3, (i) {
      final v = ((_c.value * 3) - i).clamp(0.0, 1.0);
      return Container(width: 5, height: 5,
        decoration: BoxDecoration(shape: BoxShape.circle,
          color: AppColors.darkAccentLt.withOpacity(0.4 + v * 0.6)));
    })));
}

class _ReplyBar extends StatelessWidget {
  final Map<String, dynamic> msg;
  final VoidCallback onCancel;
  const _ReplyBar({required this.msg, required this.onCancel});
  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.darkBg2,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(children: [
      const Icon(Icons.reply_rounded, color: AppColors.darkAccentLt, size: 18),
      const SizedBox(width: 8),
      Container(width: 3, height: 36, color: AppColors.darkAccentLt),
      const SizedBox(width: 8),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(msg['sender_name'] ?? 'Вы', style: const TextStyle(color: AppColors.darkAccentLt, fontSize: 12, fontWeight: FontWeight.w600)),
        Text(msg['text'] ?? '📷 Медиа', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.darkText2, fontSize: 12)),
      ])),
      IconButton(icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.darkText2), onPressed: onCancel),
    ]),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/api/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/screens/settings_screen.dart';
import '../../contacts/screens/contacts_screen.dart';
import 'chat_screen.dart';

class ChatsListScreen extends ConsumerStatefulWidget {
  const ChatsListScreen({super.key});
  @override
  ConsumerState<ChatsListScreen> createState() => _State();
}

class _State extends ConsumerState<ChatsListScreen> {
  final _searchCtrl = TextEditingController();
  bool _searching = false;
  String _q = '';
  int _tab = 0;

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final chatsAsync = ref.watch(chatsProvider);

    return Scaffold(
      backgroundColor: AppColors.darkBg,
      appBar: _searching ? _searchBar() : _normalBar(),
      body: Column(children: [
        if (!_searching) _tabs(),
        Expanded(child: chatsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.darkAccentLt)),
          error: (e, _) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off_rounded, size: 48, color: AppColors.darkText2),
            const SizedBox(height: 12),
            Text('$e', style: const TextStyle(color: AppColors.darkText2)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: () => ref.read(chatsProvider.notifier).load(), child: const Text('Повторить')),
          ])),
          data: (chats) {
            var list = chats;
            if (_tab == 1) list = list.where((c) => c['type'] == 'group' || c['type'] == 'channel').toList();
            if (_tab == 2) list = list.where((c) => c['type'] == 'private').toList();
            if (_q.isNotEmpty) list = list.where((c) => (c['display_name'] ?? c['name'] ?? '').toString().toLowerCase().contains(_q.toLowerCase())).toList();
            if (list.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.chat_bubble_outline, size: 56, color: AppColors.darkText2),
              const SizedBox(height: 12),
              Text(_q.isNotEmpty ? 'Ничего не найдено' : 'Нет чатов', style: const TextStyle(color: AppColors.darkText2)),
            ]));
            return RefreshIndicator(
              onRefresh: () => ref.read(chatsProvider.notifier).load(),
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (ctx, i) => _ChatTile(chat: list[i], onTap: () => _open(list[i])),
              ),
            );
          },
        )),
      ]),
      floatingActionButton: FloatingActionButton(
        onPressed: _showNew,
        backgroundColor: AppColors.darkAccent,
        child: const Icon(Icons.edit_rounded, color: Colors.white)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (i) {
          if (i == 1) Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactsScreen()));
          if (i == 3) Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Чаты'),
          NavigationDestination(icon: Icon(Icons.contacts_outlined), selectedIcon: Icon(Icons.contacts), label: 'Контакты'),
          NavigationDestination(icon: Icon(Icons.call_outlined), selectedIcon: Icon(Icons.call), label: 'Звонки'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Настройки'),
        ],
      ),
    );
  }

  PreferredSizeWidget _normalBar() => AppBar(
    title: const Text('Gram'),
    leading: IconButton(icon: const Icon(Icons.menu_rounded), onPressed: () =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
    actions: [IconButton(icon: const Icon(Icons.search_rounded), onPressed: () => setState(() => _searching = true))],
  );

  PreferredSizeWidget _searchBar() => AppBar(
    leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => setState(() { _searching = false; _q = ''; _searchCtrl.clear(); })),
    title: TextField(
      controller: _searchCtrl, autofocus: true,
      style: const TextStyle(color: Colors.white),
      decoration: const InputDecoration(hintText: 'Поиск...', border: InputBorder.none, hintStyle: TextStyle(color: AppColors.darkText2)),
      onChanged: (v) => setState(() => _q = v),
    ),
  );

  Widget _tabs() {
    const tabs = ['Все', 'Группы', 'Личные'];
    return SizedBox(height: 40, child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemCount: tabs.length,
      itemBuilder: (_, i) => GestureDetector(
        onTap: () => setState(() => _tab = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: _tab == i ? AppColors.darkAccent : AppColors.darkBg2,
            borderRadius: BorderRadius.circular(20)),
          child: Text(tabs[i], style: TextStyle(
            color: _tab == i ? Colors.white : AppColors.darkText2,
            fontSize: 13, fontWeight: FontWeight.w500)),
        ),
      ),
    ));
  }

  void _open(Map<String, dynamic> chat) {
    ref.read(chatsProvider.notifier).markRead(chat['id']);
    Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chat: chat)));
  }

  void _showNew() => showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.darkBg2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 8),
      Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[700], borderRadius: BorderRadius.circular(2))),
      const SizedBox(height: 12),
      ListTile(leading: const Icon(Icons.person_add_outlined, color: AppColors.darkAccentLt),
        title: const Text('Новый чат', style: TextStyle(color: Colors.white)),
        onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactsScreen())); }),
      ListTile(leading: const Icon(Icons.group_add_outlined, color: AppColors.darkAccentLt),
        title: const Text('Новая группа', style: TextStyle(color: Colors.white)),
        onTap: () { Navigator.pop(context); _createGroup(); }),
      const SizedBox(height: 8),
    ])),
  );

  void _createGroup() {
    final ctrl = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: AppColors.darkBg2,
      title: const Text('Новая группа', style: TextStyle(color: Colors.white)),
      content: TextField(controller: ctrl, style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(hintText: 'Название', hintStyle: TextStyle(color: AppColors.darkText2))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена', style: TextStyle(color: AppColors.darkText2))),
        TextButton(onPressed: () async {
          if (ctrl.text.trim().isEmpty) return;
          Navigator.pop(context);
          final chat = await ApiClient.instance.createGroup(name: ctrl.text.trim());
          if (mounted) { ref.read(chatsProvider.notifier).load(); _open(chat); }
        }, child: const Text('Создать', style: TextStyle(color: AppColors.darkAccentLt))),
      ],
    ));
  }
}

class _ChatTile extends StatelessWidget {
  final Map<String, dynamic> chat;
  final VoidCallback onTap;
  const _ChatTile({required this.chat, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = chat['display_name'] ?? chat['name'] ?? 'Чат';
    final preview = _preview();
    final time = _time();
    final unread = chat['unread_count'] ?? 0;
    final avatar = chat['display_avatar'] ?? chat['avatar_url'];
    final colors = [0xFFE17055, 0xFF6C5CE7, 0xFF00B894, 0xFFFD79A8, 0xFF0984E3, 0xFF00CEC9];
    final color = Color(colors[name.hashCode.abs() % colors.length]);

    return InkWell(onTap: onTap, child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(children: [
        CircleAvatar(radius: 26, backgroundColor: color,
          backgroundImage: avatar != null ? CachedNetworkImageProvider(ApiClient.mediaUrl(avatar)) : null,
          child: avatar == null ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)) : null),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15))),
            if (time != null) Text(time, style: TextStyle(
              color: unread > 0 ? AppColors.darkAccentLt : AppColors.darkText2, fontSize: 12)),
          ]),
          const SizedBox(height: 3),
          Row(children: [
            Expanded(child: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.darkText2, fontSize: 13))),
            if (unread > 0) Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: AppColors.darkAccent, borderRadius: BorderRadius.circular(12)),
              child: Text(unread > 99 ? '99+' : '$unread',
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600))),
          ]),
        ])),
      ]),
    ));
  }

  String _preview() {
    final t = chat['last_msg_type'] ?? 'text';
    final txt = chat['last_msg_text'];
    if (txt == null) return 'Нет сообщений';
    if (t == 'image') return '📷 Фото';
    if (t == 'video') return '🎥 Видео';
    if (t == 'voice') return '🎤 Голосовое';
    if (t == 'file') return '📎 Файл';
    return txt;
  }

  String? _time() {
    final s = chat['last_msg_time'];
    if (s == null) return null;
    final dt = DateTime.tryParse(s);
    if (dt == null) return null;
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) return '${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
    if (diff.inDays == 1) return 'вчера';
    if (diff.inDays < 7) return ['пн','вт','ср','чт','пт','сб','вс'][dt.weekday - 1];
    return '${dt.day.toString().padLeft(2,'0')}.${dt.month.toString().padLeft(2,'0')}';
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../chat/screens/chat_screen.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});
  @override
  ConsumerState<ContactsScreen> createState() => _State();
}

class _State extends ConsumerState<ContactsScreen> {
  final _ctrl = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _loading = false;

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  Future<void> _search(String q) async {
    if (q.length < 2) { setState(() => _results = []); return; }
    setState(() => _loading = true);
    try {
      final r = await ApiClient.instance.searchUsers(q);
      setState(() => _results = List<Map<String, dynamic>>.from(r.map((u) => Map<String, dynamic>.from(u))));
    } finally { setState(() => _loading = false); }
  }

  Future<void> _open(Map<String, dynamic> user) async {
    final chat = await ApiClient.instance.getOrCreatePrivate(user['id']);
    await ApiClient.instance.addContact(user['id']);
    if (mounted) {
      ref.read(chatsProvider.notifier).load();
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ChatScreen(chat: chat)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.darkBg,
    appBar: AppBar(title: const Text('Найти пользователя')),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(12),
        child: TextField(
          controller: _ctrl, autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Имя, username или телефон',
            hintStyle: const TextStyle(color: AppColors.darkText2),
            filled: true, fillColor: AppColors.darkBg2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.darkText2),
            suffixIcon: _loading ? const Padding(padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.darkAccentLt)) : null),
          onChanged: _search)),
      Expanded(child: _results.isEmpty
        ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.person_search_rounded, size: 56, color: AppColors.darkText2),
            const SizedBox(height: 12),
            const Text('Введите имя или username', style: TextStyle(color: AppColors.darkText2)),
          ]))
        : ListView.builder(
            itemCount: _results.length,
            itemBuilder: (_, i) {
              final u = _results[i];
              final name = u['name'] ?? '';
              final colors = [0xFFE17055, 0xFF6C5CE7, 0xFF00B894, 0xFFFD79A8, 0xFF0984E3];
              final color = Color(colors[name.hashCode.abs() % colors.length]);
              return ListTile(
                leading: CircleAvatar(radius: 22, backgroundColor: color,
                  backgroundImage: u['avatar_url'] != null ? NetworkImage(ApiClient.mediaUrl(u['avatar_url'])) : null,
                  child: u['avatar_url'] == null ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)) : null),
                title: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                subtitle: Text(u['username'] != null ? '@${u['username']}' : u['phone'] ?? '',
                  style: const TextStyle(color: AppColors.darkText2, fontSize: 12)),
                onTap: () => _open(u),
              );
            })),
    ]),
  );
}

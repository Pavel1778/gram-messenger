// settings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/api/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../main.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(meProvider);
    final dark = ref.watch(themeModeProvider);
    final name = user?['name'] ?? '';
    final avatar = user?['avatar_url'];

    return Scaffold(
      backgroundColor: AppColors.darkBg,
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(children: [
        // Profile card
        InkWell(
          onTap: () => _editProfile(context, ref, user),
          child: Container(
            padding: const EdgeInsets.all(16), color: AppColors.darkBg2,
            child: Row(children: [
              Stack(children: [
                CircleAvatar(radius: 30, backgroundColor: AppColors.darkAccent,
                  backgroundImage: avatar != null ? NetworkImage(ApiClient.mediaUrl(avatar)) : null,
                  child: avatar == null ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600)) : null),
                Positioned(right: 0, bottom: 0, child: GestureDetector(
                  onTap: () => _changeAvatar(context, ref),
                  child: Container(width: 20, height: 20,
                    decoration: const BoxDecoration(color: AppColors.darkAccentLt, shape: BoxShape.circle),
                    child: const Icon(Icons.camera_alt_rounded, size: 12, color: Colors.white)))),
              ]),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                Text(user?['phone'] ?? user?['email'] ?? user?['username'] ?? '',
                  style: const TextStyle(color: AppColors.darkText2, fontSize: 13)),
              ])),
              const Icon(Icons.chevron_right_rounded, color: AppColors.darkText2),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Container(color: AppColors.darkBg2, child: Column(children: [
          ListTile(leading: const Icon(Icons.dark_mode_outlined, color: AppColors.darkAccentLt),
            title: const Text('Тёмная тема', style: TextStyle(color: Colors.white)),
            trailing: Switch(value: dark, activeColor: AppColors.darkAccentLt,
              onChanged: (v) { Hive.box('settings').put('dark_mode', v); ref.read(themeModeProvider.notifier).state = v; })),
        ])),
        const SizedBox(height: 8),
        Container(color: AppColors.darkBg2, child: Column(children: [
          ListTile(leading: const Icon(Icons.info_outline_rounded, color: AppColors.darkAccentLt),
            title: const Text('О приложении', style: TextStyle(color: Colors.white)),
            trailing: const Text('v1.0.0', style: TextStyle(color: AppColors.darkText2))),
        ])),
        const SizedBox(height: 16),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: () => ref.read(authProvider.notifier).logout(),
            icon: const Icon(Icons.exit_to_app_rounded, color: Colors.redAccent),
            label: const Text('Выйти', style: TextStyle(color: Colors.redAccent)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.redAccent),
              padding: const EdgeInsets.all(14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
        const SizedBox(height: 32),
      ]),
    );
  }

  void _editProfile(BuildContext context, WidgetRef ref, Map<String, dynamic>? user) {
    final nCtrl = TextEditingController(text: user?['name'] ?? '');
    final bCtrl = TextEditingController(text: user?['bio'] ?? '');
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: AppColors.darkBg2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Редактировать', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          TextField(controller: nCtrl, style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(labelText: 'Имя', labelStyle: TextStyle(color: AppColors.darkText2))),
          const SizedBox(height: 12),
          TextField(controller: bCtrl, maxLines: 3, style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(labelText: 'О себе', labelStyle: TextStyle(color: AppColors.darkText2))),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await ApiClient.instance.updateProfile(name: nCtrl.text.trim(), bio: bCtrl.text.trim());
                await ref.read(authProvider.notifier)._init();
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.darkAccent),
              child: const Text('Сохранить', style: TextStyle(color: Colors.white)))),
        ]))));
  }

  void _changeAvatar(BuildContext context, WidgetRef ref) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x == null) return;
    await ApiClient.instance.uploadAvatar(x.path);
  }
}

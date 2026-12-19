import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

Future<({String path, String url})> uploadAvatar(
  SupabaseClient client,
  String userId,
  String imagePath,
) async {
  final dot = imagePath.lastIndexOf('.');
  final extension = dot == -1 ? '.jpg' : imagePath.substring(dot).toLowerCase();
  final path =
      '$userId/avatar_${DateTime.now().millisecondsSinceEpoch}$extension';
  final contentType = switch (extension) {
    '.png' => 'image/png',
    '.webp' => 'image/webp',
    _ => 'image/jpeg',
  };

  final avatars = client.storage.from('avatars');
  await avatars.upload(
    path,
    File(imagePath),
    fileOptions: FileOptions(upsert: true, contentType: contentType),
  );
  return (path: path, url: avatars.getPublicUrl(path));
}

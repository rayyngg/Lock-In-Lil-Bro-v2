import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:lock_in_lil_bro/models/app_user_profile.dart';
import 'package:lock_in_lil_bro/services/auth_service.dart';
import 'package:lock_in_lil_bro/services/profile_service.dart';
import 'package:lock_in_lil_bro/views/calendar_shop_view.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final ImagePicker _imagePicker = ImagePicker();

  AppUserProfile? _profile;

  bool _isLoading = true;
  bool _isSavingImage = false;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();

    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await ProfileService.fetchCurrentProfile();

      if (!mounted) return;

      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error loading profile: $error');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not load profile: $error')));
    }
  }

  Future<void> _editUsername() async {
    final profile = _profile;

    if (profile == null) return;

    var draft = profile.username;

    final newUsername = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit username'),
          content: TextFormField(
            initialValue: draft,
            onChanged: (value) => draft = value,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Username',
              border: OutlineInputBorder(),
            ),
            onFieldSubmitted: (value) {
              Navigator.of(context).pop(value.trim());
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop(draft.trim());
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newUsername == null || newUsername.trim().isEmpty) {
      return;
    }

    try {
      final updatedProfile = await ProfileService.updateUsername(newUsername);

      if (!mounted) return;

      setState(() {
        _profile = updatedProfile;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Username updated.')));
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update username: $error')),
      );
    }
  }

  Future<void> _showProfilePictureOptions() async {
    final profile = _profile;

    if (profile == null) return;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final hasProfileImage =
            profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library),
                  title: const Text('Choose from gallery'),
                  onTap: () async {
                    Navigator.of(context).pop();

                    await _pickProfileImage();
                  },
                ),

                if (hasProfileImage)
                  ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('Remove current photo'),
                    onTap: () async {
                      Navigator.of(context).pop();

                      await _removeProfileImage();
                    },
                  ),

                ListTile(
                  leading: const Icon(Icons.close),
                  title: const Text('Cancel'),
                  onTap: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickProfileImage() async {
    try {
      setState(() {
        _isSavingImage = true;
      });

      final pickedImage = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1024,
        requestFullMetadata: false,
      );

      if (pickedImage == null) {
        if (!mounted) return;

        setState(() {
          _isSavingImage = false;
        });

        return;
      }

      final updatedProfile = await ProfileService.updateAvatar(
        pickedImage.path,
      );

      if (!mounted) return;

      setState(() {
        _profile = updatedProfile;
        _isSavingImage = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile picture updated.')));
    } catch (error) {
      debugPrint('Error picking profile image: $error');

      if (!mounted) return;

      setState(() {
        _isSavingImage = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update profile picture: $error')),
      );
    }
  }

  Future<void> _removeProfileImage() async {
    try {
      final updatedProfile = await ProfileService.removeAvatar();

      if (!mounted) return;

      setState(() {
        _profile = updatedProfile;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile picture removed.')));
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove profile picture: $error')),
      );
    }
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Log out?'),
          content: const Text(
            'You will need to log in again to use this profile on this device.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              child: const Text('Log out'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true) {
      return;
    }

    setState(() {
      _isLoggingOut = true;
    });

    try {
      await AuthService.signOut();

      if (!mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoggingOut = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not log out: $error')));
    }
  }

  Future<void> _openShop() async {
    final profile = _profile;
    if (profile == null) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CalendarShopView(initialCredits: profile.credits),
      ),
    );
    await _loadProfile();
  }

  Widget _buildProfileAvatar(AppUserProfile profile) {
    final hasAvatar =
        profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: 56,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          backgroundImage: hasAvatar
              ? ResizeImage(
                  NetworkImage(profile.avatarUrl!),
                  width: (112 * MediaQuery.devicePixelRatioOf(context)).ceil(),
                )
              : null,
          child: hasAvatar
              ? null
              : Icon(
                  Icons.person,
                  size: 64,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
        ),

        Positioned(
          right: -2,
          bottom: -2,
          child: Material(
            color: Theme.of(context).colorScheme.primary,
            shape: const CircleBorder(),
            elevation: 2,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSavingImage ? null : _showProfilePictureOptions,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: _isSavingImage
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : Icon(
                        Icons.edit,
                        size: 18,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: theme.colorScheme.inversePrimary,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : profile == null
            ? const Center(child: Text('Could not load profile.'))
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: Column(
                      children: [
                        _buildProfileAvatar(profile),

                        const SizedBox(height: 16),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                profile.username,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                            const SizedBox(width: 8),

                            IconButton(
                              tooltip: 'Edit username',
                              onPressed: _editUsername,
                              icon: const Icon(Icons.edit),
                            ),
                          ],
                        ),

                        if (profile.email != null)
                          Text(
                            profile.email!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.person_outline),
                          title: const Text('Username'),
                          subtitle: Text(profile.username),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _editUsername,
                        ),

                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.monetization_on_outlined),
                          title: const Text('Bro Coins'),
                          subtitle: Text('${profile.credits}'),
                          trailing: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(100, 48),
                            ),
                            onPressed: _openShop,
                            icon: const Icon(Icons.storefront, size: 18),
                            label: const Text('Shop'),
                          ),
                        ),

                        ListTile(
                          leading: const Icon(Icons.image_outlined),
                          title: const Text('Profile picture'),
                          subtitle: Text(
                            profile.avatarUrl == null
                                ? 'Default blank icon'
                                : 'Custom photo selected',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _showProfilePictureOptions,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  Card(
                    child: ListTile(
                      leading: _isLoggingOut
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(Icons.logout, color: theme.colorScheme.error),
                      title: Text(
                        'Log out',
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: _isLoggingOut ? null : _logout,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/focus_session.dart';
import 'package:lock_in_lil_bro/services/focus_mode_service.dart';
import 'package:lock_in_lil_bro/services/focus_session_repository.dart';

class FocusView extends StatefulWidget {
  const FocusView({super.key, this.onCompleted});

  final VoidCallback? onCompleted;

  @override
  State<FocusView> createState() => _FocusViewState();
}

class _FocusViewState extends State<FocusView> with WidgetsBindingObserver {
  final FocusSessionRepository _repository = FocusSessionRepository();

  final List<FocusSession> _sessions = [];

  Timer? _timer;
  final _focusClock = Stopwatch();
  FocusSession? _activeSession;

  final _elapsed = ValueNotifier(Duration.zero);
  bool _visible = false;

  bool _isLoading = true;
  bool _busy = false;
  bool _backgrounded = false;
  int _disruptions = 0;
  bool get _isFocusActive => _activeSession != null;
  bool get _pendingSave => _isFocusActive && !_focusClock.isRunning;

  int? _previousDndFilter;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    _loadSessions();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _syncDisplay();
  }

  // The stopwatch measures the session independently of tab visibility.
  // Only the timer label needs a periodic rebuild, and only on screen.
  void _syncDisplay() {
    if (!_focusClock.isRunning || !_visible || _backgrounded) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _elapsed.value = _focusClock.elapsed;
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      _elapsed.value = _focusClock.elapsed;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _elapsed.dispose();
    if (_focusClock.isRunning) {
      _focusClock.stop();
      unawaited(_releaseControls());
    }

    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_focusClock.isRunning) return;

    // Flutter can emit both hidden and paused for one trip away. A brief
    // inactive state (e.g. the screen pinning prompt) does not count.
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      if (!_backgrounded) _disruptions++;
      _backgrounded = true;
      _syncDisplay();
    } else if (state == AppLifecycleState.resumed) {
      _backgrounded = false;
      _syncDisplay();
      unawaited(
        FocusModeService.startLockTask().catchError((error) {
          debugPrint('Could not reapply lock task after app resume: $error');
        }),
      );
    }
  }

  Future<void> _loadSessions() async {
    try {
      final sessions = await _repository.fetchSessions();

      if (!mounted) return;

      setState(() {
        // A save can now finish before the first history response.
        final known = _sessions.map((session) => session.id).toSet();
        _sessions.addAll(
          sessions.where((session) => !known.contains(session.id)),
        );
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error loading focus sessions: $error');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleFocus() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_isFocusActive) {
        await _stopFocus();
      } else {
        await _startFocus();
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _pendingSave
                ? 'Could not save session. Tap Retry save to try again.'
                : 'Could not start Focus Mode: $error',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startFocus() async {
    final hasPermission = await FocusModeService.canStartSession();

    if (!hasPermission) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please grant Do Not Disturb access, then return and start Focus Mode again.',
          ),
        ),
      );

      await FocusModeService.openDndSettings();
      return;
    }

    if (!mounted) return;
    final session = await _repository.startSession();
    if (!mounted) return;

    if (FocusModeService.isIOS) {
      try {
        await FocusModeService.setFocusActive(true);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Focus started, but reminders may still appear.'),
            ),
          );
        }
      }
    } else {
      _previousDndFilter = await FocusModeService.enableDnd();
      if (mounted) {
        try {
          await FocusModeService.startLockTask();
        } catch (error) {
          debugPrint('Could not start lock task / screen pinning: $error');
        }
      }
    }

    if (!mounted) {
      await _releaseControls();
      return;
    }
    _focusClock
      ..reset()
      ..start();
    setState(() {
      _activeSession = session;
      _backgrounded = false;
      _disruptions = 0;
    });
    _syncDisplay();
  }

  Future<void> _releaseControls() async {
    if (FocusModeService.isIOS) {
      try {
        await FocusModeService.setFocusActive(false);
      } catch (error) {
        debugPrint('Could not restore foreground reminders: $error');
      }
      return;
    }
    try {
      await FocusModeService.disableDnd(previousFilter: _previousDndFilter);
    } catch (error) {
      debugPrint('Could not disable DND: $error');
    }
    try {
      await FocusModeService.stopLockTask();
    } catch (error) {
      debugPrint('Could not stop lock task / screen pinning: $error');
    }
  }

  Future<void> _stopFocus() async {
    // Freeze the first stop attempt. Neither network retries nor callbacks
    // from releasing screen pinning should add time or disruptions.
    if (!_pendingSave) {
      _focusClock.stop();
      _syncDisplay();
      _elapsed.value = _focusClock.elapsed;
      await _releaseControls();
    }
    final reward = await _repository.endSessionAndAward(
      sessionId: _activeSession!.id,
      duration: _focusClock.elapsed,
      disruptionCount: _disruptions,
    );

    final completedSession = reward.session;

    if (!mounted) return;

    setState(() {
      _activeSession = null;
      _elapsed.value = Duration.zero;
      _previousDndFilter = null;

      _sessions.removeWhere((session) => session.id == completedSession.id);
      _sessions.insert(0, completedSession);
    });

    widget.onCompleted?.call();
    if (reward.creditsAwarded > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Successful focus session! +${reward.creditsAwarded} Bro Coins. Total: ${reward.totalCredits}',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            completedSession.broCoinsAwarded > 0
                ? 'Session saved. Your Bro Coins were already credited.'
                : completedSession.durationSeconds < 1800
                ? 'Focus session saved. Reach 30 minutes to earn Bro Coins.'
                : 'Session saved. You need 30 minutes of focus time that has not already earned coins.',
          ),
        ),
      );
    }
  }

  Future<void> _showFocusControls() async {
    bool? guidedAccess;
    try {
      guidedAccess = await FocusModeService.isGuidedAccessActive();
    } catch (error) {
      debugPrint('Could not read Guided Access status: $error');
    }
    if (!mounted) return;
    final instructions = guidedAccess == true
        ? 'Guided Access is active.'
        : 'To stay in this app, turn on Guided Access in Settings → Accessibility. '
              'Return here and triple-click the side, top or Home button.';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Focus controls'),
        content: Text(
          'Lock In quiets task alerts while this app is on screen. '
          'To silence other apps, turn on Do Not Disturb in Control Center.\n\n'
          '$instructions\n\n'
          'End Guided Access before making an emergency call. '
          'Stopping the timer leaves your system settings as you set them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    final hh = hours.toString().padLeft(2, '0');
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');

    return '$hh:$mm:$ss';
  }

  String _formatDateTime(DateTime dateTime) {
    final month = dateTime.month.toString().padLeft(2, '0');
    final day = dateTime.day.toString().padLeft(2, '0');
    final year = dateTime.year.toString();

    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');

    return '$month/$day/$year $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Column(
                      children: [
                        Text(
                          'Focus Mode',
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 3),
                        Container(
                          width: 150,
                          height: 7,
                          decoration: BoxDecoration(
                            color: const Color(0xFF004C3A),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  Icon(
                    _isFocusActive
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    size: 190,
                    color: theme.colorScheme.primary,
                  ),

                  const SizedBox(height: 18),

                  RepaintBoundary(
                    child: ValueListenableBuilder<Duration>(
                      valueListenable: _elapsed,
                      builder: (_, elapsed, _) => Text(
                        _formatDuration(elapsed),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'DM Sans',
                          fontSize: 50,
                          height: 1,
                          fontWeight: FontWeight.w400,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Center(
                    child: FilledButton(
                      onPressed: _busy ? null : _toggleFocus,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(176, 64),
                      ),
                      child: Text(
                        _pendingSave
                            ? 'Retry save'
                            : _isFocusActive
                            ? 'Locked In'
                            : 'Lock In',
                      ),
                    ),
                  ),

                  if (FocusModeService.isIOS)
                    Center(
                      child: TextButton(
                        onPressed: _showFocusControls,
                        child: const Text('Do Not Disturb & Guided Access'),
                      ),
                    ),
                  const SizedBox(height: 18),

                  Text('History', style: theme.textTheme.headlineSmall),

                  const SizedBox(height: 8),
                ],
              ),
            ),
            if (_isLoading && _sessions.isEmpty)
              const SliverToBoxAdapter(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_sessions.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    'No focus sessions yet.',
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              )
            else
              SliverList.separated(
                itemCount: _sessions.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final session = _sessions[index];

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: Colors.black,
                        foregroundColor: theme.colorScheme.primary,
                        child: const Icon(Icons.schedule),
                      ),
                      title: Text(
                        session.durationLabel,
                        style: theme.textTheme.titleLarge,
                      ),
                      subtitle: Text(
                        'Started ${_formatDateTime(session.startedAt)}'
                        '\nDisruptions: ${session.disruptionCount}',
                      ),
                      trailing: session.endedAt == null
                          ? const Text('Active')
                          : session.broCoinsAwarded > 0
                          ? Text('+${session.broCoinsAwarded} 🪙')
                          : null,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

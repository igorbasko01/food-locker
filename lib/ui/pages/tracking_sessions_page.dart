import 'dart:async';

import 'package:food_locker/features/bracelet/data/bracelet_manager.dart';
import 'package:food_locker/features/bracelet/data/session_export.dart';
import 'package:food_locker/features/bracelet/data/tracking_session.dart';
import 'package:food_locker/features/bracelet/data/tracking_session_manager.dart';
import 'package:food_locker/features/settings/data/backup_file_sink.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Records the bracelet's IMU stream as named sessions, labelled by the Bite
/// taps made while they run, and lists the ones recorded so far.
class TrackingSessionsPage extends StatefulWidget {
  const TrackingSessionsPage({super.key});

  @override
  State<TrackingSessionsPage> createState() => _TrackingSessionsPageState();
}

class _TrackingSessionsPageState extends State<TrackingSessionsPage> {
  late final TrackingSessionManager _manager;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _manager = context.read<TrackingSessionManager>()..addListener(_onChange);
    // Keeps the elapsed time moving between packets.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _manager.active != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _manager.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final error = _manager.error;
    if (error == null || !mounted) return;
    _manager.clearError();
    final message = switch (error) {
      SessionError.startFailed =>
        "The bracelet didn't start streaming, so nothing was recorded.",
      SessionError.disconnected =>
        'The bracelet disconnected, so the session ended.',
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _start() async {
    final input = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _SessionDialog(
        title: 'Start a session',
        action: 'Start',
        name: DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
      ),
    );
    if (input == null) return;
    await _manager.start(name: input.$1, notes: input.$2);
  }

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<TrackingSessionManager>();
    final bracelet = context.watch<BraceletManager>();
    final active = manager.active;
    return Scaffold(
      appBar: AppBar(title: const Text('Sessions')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (active == null) ...[
            FilledButton.icon(
              onPressed: bracelet.isConnected &&
                      !manager.isStarting &&
                      bracelet.imuCheck == null
                  ? _start
                  : null,
              icon: const Icon(Icons.fiber_manual_record),
              label: const Text('Start'),
            ),
            if (!bracelet.isConnected)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Connect the bracelet to record a session.'),
              ),
          ] else
            _RunningCard(session: active, manager: manager),
          const SizedBox(height: 16),
          if (manager.sessions.isEmpty)
            const Text(
              'No sessions yet. Start one, eat as usual and tap the Bite button '
              'on Home for every bite: the taps become the labels.',
            ),
          for (final s in manager.sessions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.name),
              subtitle: Text(
                '${DateFormat('d MMM HH:mm').format(DateTime.fromMillisecondsSinceEpoch(s.startedMs))}'
                ' · ${formatSessionDuration(s.duration)} · ${s.samples} samples'
                ' · ${s.gaps} gaps · ${manager.biteCount(s)} bites',
              ),
              trailing: s.endedBy == SessionEnd.stopped
                  ? const Icon(Icons.chevron_right)
                  : Chip(label: Text(s.endedBy?.json.replaceAll('_', ' ') ?? 'open')),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => SessionDetailPage(session: s),
              )),
            ),
        ],
      ),
    );
  }
}

class _RunningCard extends StatelessWidget {
  const _RunningCard({required this.session, required this.manager});

  final TrackingSession session;
  final TrackingSessionManager manager;

  @override
  Widget build(BuildContext context) {
    final live = manager.live;
    final hz = live.effectiveHz;
    final elapsed = Duration(
        milliseconds:
            DateTime.now().millisecondsSinceEpoch - session.startedMs);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(session.name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('Recording · ${formatSessionDuration(elapsed)}'),
            Text('${live.samples} samples · '
                '${hz == null ? '—' : hz.toStringAsFixed(1)} / s · '
                '${live.gaps} gaps'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: manager.isStarting ? null : manager.stop,
              icon: const Icon(Icons.stop),
              label: const Text('Stop'),
            ),
          ],
        ),
      ),
    );
  }
}

/// One session's details, with edit, share and delete.
class SessionDetailPage extends StatelessWidget {
  const SessionDetailPage({super.key, required this.session});

  final TrackingSession session;

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<TrackingSessionManager>();
    // Show the stored copy, which an edit replaces.
    final current = manager.sessions.firstWhere(
      (s) => s.id == session.id,
      orElse: () => session,
    );
    String time(int? ms) => ms == null
        ? '—'
        : DateFormat('yyyy-MM-dd HH:mm:ss')
            .format(DateTime.fromMillisecondsSinceEpoch(ms));
    final rows = <(String, String)>[
      ('Started', time(current.startedMs)),
      ('Ended', time(current.endedMs)),
      ('Duration', formatSessionDuration(current.duration)),
      ('Ended by', current.endedBy?.json.replaceAll('_', ' ') ?? '—'),
      ('Samples', '${current.samples}'),
      ('Gaps', '${current.gaps} (${current.missingSamples} samples lost)'),
      ('Bites', '${manager.biteCount(current)}'),
      ('Device', current.deviceModel ?? current.deviceId ?? '—'),
      ('App version', current.appVersion ?? '—'),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(current.name),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit),
            onPressed: () => _edit(context, manager, current),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (current.notes.isNotEmpty) ...[
            Text(current.notes),
            const SizedBox(height: 8),
          ],
          for (final (label, value) in rows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(label),
              trailing: Text(value),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _share(manager, current),
            icon: const Icon(Icons.share),
            label: const Text('Share'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _delete(context, manager, current),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, TrackingSessionManager manager,
      TrackingSession current) async {
    final input = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _SessionDialog(
        title: 'Edit session',
        action: 'Save',
        name: current.name,
        notes: current.notes,
      ),
    );
    if (input == null) return;
    await manager.rename(current, name: input.$1, notes: input.$2);
  }

  Future<void> _share(
      TrackingSessionManager manager, TrackingSession current) async {
    final bytes = await manager.exportZip(current);
    await createBackupFileSink().save(sessionZipName(current), bytes);
  }

  Future<void> _delete(BuildContext context, TrackingSessionManager manager,
      TrackingSession current) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this session?'),
        content: const Text('Its recorded motion data is removed for good.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await manager.delete(current);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _SessionDialog extends StatefulWidget {
  const _SessionDialog({
    required this.title,
    required this.action,
    required this.name,
    this.notes = '',
  });

  final String title;
  final String action;
  final String name;
  final String notes;

  @override
  State<_SessionDialog> createState() => _SessionDialogState();
}

class _SessionDialogState extends State<_SessionDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _notes = TextEditingController(text: widget.notes);

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _notes,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
            maxLines: 3,
            minLines: 1,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _name.text.trim().isEmpty
              ? null
              : () => Navigator.of(context)
                  .pop((_name.text.trim(), _notes.text.trim())),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

/// [d] as `m:ss`, or `h:mm:ss` from an hour.
String formatSessionDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

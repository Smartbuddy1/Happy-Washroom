import 'user_message.dart';
import 'package:material_ui/material_ui.dart';

import 'outlet_notifications.dart';
import 'outlet_style.dart';
import 'ro_session.dart';
import 'outlet_error.dart';

class NotificationCentre extends StatefulWidget {
  const NotificationCentre({
    required this.session,
    required this.alerts,
    required this.openAlert,
    super.key,
  });
  final RoSession session;
  final List<Map<String, dynamic>> alerts;
  final void Function(Map) openAlert;
  @override
  State<NotificationCentre> createState() => _Centre();
}

class _Centre extends State<NotificationCentre> with WidgetsBindingObserver {
  Map prefs = {};
  late List<Map> alerts = widget.alerts;
  Future<void> checkNow() async {
    widget.session.retryConnection();
    final r = await widget.session.readView('alerts');
    alerts = (r.data as List).cast<Map>();
    if (r.savedAt != null) throw const UserMessage('Offline · showing saved alerts.');
    await OutletNotifications.check(widget.session, fresh: alerts);
  }

  @override
  void didUpdateWidget(NotificationCentre old) {
    super.didUpdateWidget(old);
    if (old.alerts != widget.alerts) alerts = widget.alerts;
  }

  bool busy = true, allowed = false;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    run(() async {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) run(() async {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      error = readableError(e);
    }
    try {
      prefs = await OutletNotifications.settings(widget.session.scope);
      allowed = await OutletNotifications.permitted();
    } catch (_) {
      error ??= 'Notification settings unavailable.';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) {
    final enabled = prefs['enabled'] == 1;
    final t = DateTime.tryParse(prefs['checked'] ?? '')?.toLocal();
    final active = alerts.where(openAlert).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Notification centre', style: display(28)),
        const SizedBox(height: 12),
        Panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Device notifications'),
                subtitle: Text('Receive alerts from your outlet while signed in'),
                value: enabled,
                onChanged: busy
                    ? null
                    : (v) => run(() async {
                        if (v) {
                          await OutletNotifications.enable(widget.session);
                          await OutletNotifications.check(widget.session);
                        } else {
                          await OutletNotifications.disable(
                            widget.session.scope,
                          );
                        }
                      }),
              ),
              if (enabled) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Critical alerts only'),
                  value: prefs['urgent'] == 1,
                  onChanged: busy
                      ? null
                      : (v) => run(
                          () => OutletNotifications.setUrgent(
                            widget.session.scope,
                            v,
                          ),
                        ),
                ),
                if (!allowed)
                  const Text(
                    'Notifications are disabled. Enable them in system settings.',
                  ),
                Text(
                  t == null
                      ? 'Waiting for the first online check.'
                      : 'Last checked · ${MaterialLocalizations.of(c).formatMediumDate(t)} · ${TimeOfDay.fromDateTime(t).format(c)}',
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    TextButton(
                      onPressed: busy ? null : () => run(checkNow),
                      child: const Text('Check now'),
                    ),
                    TextButton(
                      onPressed: busy || !allowed
                          ? null
                          : () => run(
                              () => OutletNotifications.preview(
                                widget.session.scope,
                              ),
                            ),
                      child: const Text('Test notification'),
                    ),
                  ],
                ),
              ],
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(c).colorScheme.error),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Open alerts · ${active.length}', style: display(21)),
        const SizedBox(height: 8),
        if (active.isEmpty) const Text('No open alerts for this outlet.'),
        for (final r in active)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Entry(
              Icons.notifications_outlined,
              r['message']?.toString() ?? 'Outlet alert',
              '${machineName(r)} · ${r['severity'] ?? 'Open'}',
              warm: OutletNotifications.critical(r),
              tap: () => widget.openAlert(r),
            ),
          ),
      ],
    );
  }
}

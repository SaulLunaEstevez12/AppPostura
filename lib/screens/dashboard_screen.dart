import 'package:flutter/material.dart';

import '../locator.dart';
import '../core/session_state.dart';
import '../core/api/api_service.dart';
import '../models/session_models.dart';
import '../controllers/device_status_controller.dart';
import 'package:provider/provider.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _api = locator<ApiService>();
  final _sess = locator<SessionState>();

  int _points = 0;
  bool _loading = false;
  final _ssidCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadPoints();
  }

  @override
  void dispose() {
    _ssidCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPoints() async {
    try {
      final saldo = await _api.getPoints(_sess.userId!);
      if (!mounted) return;
      setState(() => _points = saldo);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Puntos: $e')),
      );
    }
  }

  Future<void> _startSession(DeviceStatusController deviceCtl) async {
    if (_sess.currentSessionId != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ya hay una sesión activa.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      deviceCtl.resetAlerts(); // reinicia alertas al iniciar
      final id = await _api.startSession(
        SessionStart(
          userId: _sess.userId!,
          deviceName: deviceCtl.deviceId ?? 'FocusCollar',
          deviceMac: deviceCtl.deviceMac ?? 'AA:BB:CC:DD',
        ),
      );
      _sess.setSessionId(id);
      _sess.startSessionTimer();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sesión iniciada (#$id)')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Start: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _finishSession(DeviceStatusController deviceCtl) async {
    final sessionId = _sess.currentSessionId;
    if (sessionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay sesión activa.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final validMinutes = _sess.stopSessionTimer();
      final ssid = _ssidCtrl.text.trim().isEmpty ? null : _ssidCtrl.text.trim();
      final alerts = deviceCtl.alertCount;

      final resp = await _api.finishSession(
        sessionId,
        SessionFinish(validMinutes: validMinutes, alerts: alerts, ssid: ssid),
      );

      _sess.setSessionId(null);
      if (!mounted) return;
      setState(() => _points = resp.saldo);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sesión finalizada: +${resp.validMinutes} min, '
            'alertas $alerts (bonus ${resp.bonusApplied}). Saldo: ${resp.saldo}',
          ),
        ),
      );
    } catch (e) {
      _sess.startSessionTimer(); // si falla, reanuda para no perder conteo
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Finish: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtDuration(int seconds) {
    final s = seconds % 60;
    final m = (seconds ~/ 60) % 60;
    final h = seconds ~/ 3600;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(h)}:${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final name = _sess.displayName ?? 'Usuario';
    final deviceCtl = context.watch<DeviceStatusController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: AnimatedBuilder(
        animation: _sess,
        builder: (context, _) {
          final running = _sess.isSessionRunning;
          final elapsed = _sess.elapsedSeconds;
          final sessionId = _sess.currentSessionId;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Hola, $name', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                children: [
                  Chip(label: Text('Puntos: $_points')),
                  Chip(label: Text(sessionId == null ? 'Sin sesión' : 'Sesión #$sessionId')),
                  Chip(
                    label: Text('Alertas: ${deviceCtl.alertCount}'),
                    avatar: const Icon(Icons.warning_amber_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (deviceCtl.connected && deviceCtl.isOutOfPosture) ...[
                Card(
                  color: Colors.red.withOpacity(0.08),
                  child: ListTile(
                    leading: const Icon(Icons.report_problem, color: Colors.red),
                    title: const Text('¡Mala postura detectada!'),
                    subtitle: Text(
                      'Ángulo: ${deviceCtl.neckAngle.toStringAsFixed(1)}° '
                      '• Umbral: ${deviceCtl.thresholdDeg.toStringAsFixed(0)}° '
                      '${deviceCtl.baseNeckAngle != null ? '• Ref: ${deviceCtl.baseNeckAngle!.toStringAsFixed(1)}°' : ''}',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tiempo actual', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(
                        _fmtDuration(elapsed),
                        style: const TextStyle(fontSize: 36),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        running ? 'Sesión en curso…' : 'Pulsa "Iniciar sesión" para comenzar.',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 8),
              TextField(
                controller: _ssidCtrl,
                decoration: const InputDecoration(
                  labelText: 'SSID (opcional, p. ej. Starbucks_MX)',
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _loading || running ? null : () => _startSession(deviceCtl),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Iniciar sesión'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _loading || !running ? null : () => _finishSession(deviceCtl),
                      icon: const Icon(Icons.stop),
                      label: const Text('Finalizar sesión'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

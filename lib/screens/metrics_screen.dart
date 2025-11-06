import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../locator.dart';
import '../core/session_state.dart';
import '../core/api/api_service.dart';
import '../controllers/device_status_controller.dart';

class MetricsScreen extends StatefulWidget {
  const MetricsScreen({super.key});

  @override
  State<MetricsScreen> createState() => _MetricsScreenState();
}

class _MetricsScreenState extends State<MetricsScreen> {
  final _api = locator<ApiService>();
  final _sess = locator<SessionState>();
  int? _points;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPoints();
  }

  Future<void> _loadPoints() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await _api.getPoints(_sess.userId!);
      if (!mounted) return;
      setState(() => _points = p);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmt(int seconds) {
    final s = seconds % 60;
    final m = (seconds ~/ 60) % 60;
    final h = seconds ~/ 3600;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(h)}:${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final deviceCtl = context.watch<DeviceStatusController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Métricas')),
      body: AnimatedBuilder(
        animation: _sess,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  Chip(label: Text('Puntos: ${_points ?? '—'}')),
                  Chip(label: Text(_sess.isSessionRunning ? 'Sesión activa' : 'Sin sesión')),
                  Chip(label: Text('Tiempo: ${_fmt(_sess.elapsedSeconds)}')),
                  Chip(
                    label: Text('Alertas sesión: ${deviceCtl.alertCount}'),
                    avatar: const Icon(Icons.warning_amber_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Card(
                child: ListTile(
                  leading: const Icon(Icons.accessibility_new),
                  title: const Text('Postura actual'),
                  subtitle: Text(
                    'Ángulo: ${deviceCtl.neckAngle.toStringAsFixed(1)}° • '
                    'Umbral: ${deviceCtl.thresholdDeg.toStringAsFixed(0)}°'
                    '${deviceCtl.baseNeckAngle != null ? ' • Ref: ${deviceCtl.baseNeckAngle!.toStringAsFixed(1)}°' : ''}',
                  ),
                  trailing: deviceCtl.isOutOfPosture
                      ? const Icon(Icons.report_problem, color: Colors.red)
                      : const Icon(Icons.check_circle, color: Colors.green),
                ),
              ),

              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('Próximamente', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 6),
                      Text('• Historial de sesiones (minutos, alertas, bonus).'),
                      Text('• Tendencias semanales y rachas.'),
                      Text('• Historial de canjes y efecto de bonos.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Align(
                alignment: Alignment.centerLeft,
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _loadPoints,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Actualizar puntos'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text('Error: $_error', style: const TextStyle(color: Colors.red)),
              ],
            ],
          );
        },
      ),
    );
  }
}

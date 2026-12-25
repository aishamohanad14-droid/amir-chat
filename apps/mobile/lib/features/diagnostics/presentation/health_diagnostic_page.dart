import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';
import '../data/api_liveness_probe.dart';

class HealthDiagnosticPage extends StatefulWidget {
  const HealthDiagnosticPage({super.key, this.probe});

  final ApiLivenessProbe? probe;

  @override
  State<HealthDiagnosticPage> createState() => _HealthDiagnosticPageState();
}

class _HealthDiagnosticPageState extends State<HealthDiagnosticPage> {
  static const _minimumRequestInterval = Duration(seconds: 5);

  late final ApiLivenessProbe _probe = widget.probe ?? ApiLivenessProbe();
  ApiLivenessStatus _status = ApiLivenessStatus.notChecked;
  Timer? _cooldownTimer;
  bool _checking = false;
  bool _cooldownActive = false;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _probe.dispose();
    super.dispose();
  }

  Future<void> _checkHealth() async {
    if (!kDebugMode || _checking || _cooldownActive) {
      return;
    }

    setState(() {
      _checking = true;
      _cooldownActive = true;
    });
    _cooldownTimer = Timer(_minimumRequestInterval, () {
      if (mounted) {
        setState(() => _cooldownActive = false);
      }
    });

    try {
      final status = await _probe.check();
      if (mounted) {
        setState(() => _status = status);
      }
    } finally {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.apiHealthDiagnostic)),
      body: ListView(
        padding: const EdgeInsets.all(AmirSpace.lg),
        children: [
          Text(strings.apiHealthDescription),
          const SizedBox(height: AmirSpace.lg),
          Semantics(
            liveRegion: true,
            child: Text(
              _statusLabel(strings),
              key: const ValueKey('api-health-status'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: AmirSpace.lg),
          FilledButton.icon(
            onPressed: _checking || _cooldownActive ? null : _checkHealth,
            icon: _checking
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.monitor_heart_outlined),
            label: Text(strings.checkApiHealth),
          ),
          if (_cooldownActive) ...[
            const SizedBox(height: AmirSpace.sm),
            Text(strings.apiHealthRetryWait),
          ],
        ],
      ),
    );
  }

  String _statusLabel(AppStrings strings) => switch (_status) {
    ApiLivenessStatus.notChecked => strings.apiHealthNotChecked,
    ApiLivenessStatus.connected => strings.apiHealthConnected,
    ApiLivenessStatus.connectionFailed => strings.apiHealthConnectionFailed,
    ApiLivenessStatus.timeout => strings.apiHealthTimeout,
    ApiLivenessStatus.invalidResponse => strings.apiHealthInvalidResponse,
  };
}

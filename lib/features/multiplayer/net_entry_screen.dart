import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../data/providers.dart';
import 'multiplayer_controller.dart';
import 'qr_scan_screen.dart';
import 'transport/discovery.dart';
import 'transport/lan_transport.dart';

/// Start of a networked match: create a room or join one by its address.
class NetEntryScreen extends ConsumerStatefulWidget {
  const NetEntryScreen({
    super.key,
    required this.mode,
    this.rule = NetRule.classic,
  });

  final NetMode mode;
  final NetRule rule;

  @override
  ConsumerState<NetEntryScreen> createState() => _NetEntryScreenState();
}

class _NetEntryScreenState extends ConsumerState<NetEntryScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final HostScanner _scanner = HostScanner();
  bool _busy = false;
  SavedMatchInfo? _savedMatch;

  @override
  void initState() {
    super.initState();
    _scanner.start();
    ref.read(netControllerProvider.notifier).savedMatch().then((saved) {
      if (mounted) setState(() => _savedMatch = saved);
    });
    // Prefill with the name from the last networked match.
    ref.read(settingsProvider.future).then((s) {
      if (mounted && _name.text.isEmpty) _name.text = s.netPlayerName;
    });
  }

  Future<void> _resumeSaved() async {
    setState(() => _busy = true);
    await ref.read(netControllerProvider.notifier).resumeSavedMatch();
    if (!mounted) return;
    setState(() => _busy = false);
    _openRoom();
  }

  Future<void> _discardSaved() async {
    await ref.read(netControllerProvider.notifier).discardSavedMatch();
    if (mounted) setState(() => _savedMatch = null);
  }

  @override
  void dispose() {
    _scanner.close();
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  /// The entered name, or null if it is missing (the name is required).
  String? get _playerName {
    final name = _name.text.trim();
    return name.isEmpty ? null : name;
  }

  /// Saves the name for the next time and tells the player if it is missing.
  Future<String?> _requireName() async {
    final name = _playerName;
    if (name == null) {
      _showMessage(S.netNameMissing);
      return null;
    }
    await ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(netPlayerName: name));
    return name;
  }

  Future<void> _create() async {
    final name = await _requireName();
    if (name == null) return;
    setState(() => _busy = true);
    final controller = ref.read(netControllerProvider.notifier);
    await controller.createRoom(
      name: name,
      mode: widget.mode,
      rule: widget.rule,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    _openRoom();
  }

  Future<void> _scan() async {
    final host = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const QrScanScreen()));
    if (!mounted || host == null) return;
    await _joinAt(host, lanDefaultPort);
  }

  Future<void> _join() async {
    if (_address.text.trim().isEmpty) {
      _showMessage(S.netAddressMissing);
      return;
    }
    await _joinAt(_address.text, lanDefaultPort);
  }

  Future<void> _joinAt(String address, int port) async {
    final name = await _requireName();
    if (name == null) return;
    setState(() => _busy = true);
    final controller = ref.read(netControllerProvider.notifier);
    await controller.joinRoom(name: name, address: address, port: port);
    if (!mounted) return;
    setState(() => _busy = false);
    _openRoom();
  }

  void _openRoom() {
    final phase = ref.read(netControllerProvider).phase;
    if (phase == NetPhase.aborted) {
      _showMessage(ref.read(netControllerProvider).error);
      return;
    }
    context.push('/play/net/room');
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    return Scaffold(
      appBar: AppBar(title: Text(mode.label)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          TextField(
            controller: _name,
            maxLength: 20,
            decoration: const InputDecoration(labelText: S.netNameLabel),
          ),
          if (_savedMatch case final saved?) ...[
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(S.netResumeTitle),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    S.netResumeText(saved.mode.label, saved.players.join(', ')),
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.textMuted),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: S.netResume,
                    icon: Icons.play_arrow,
                    onPressed: _busy ? null : _resumeSaved,
                  ),
                  TextButton(
                    onPressed: _busy ? null : _discardSaved,
                    child: const Text(S.netResumeDiscard),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(S.netCreateTitle),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  S.netCreateText(mode.minPlayers, mode.maxPlayers),
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: S.netCreate,
                  icon: Icons.wifi_tethering,
                  onPressed: _busy ? null : _create,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(S.netFoundTitle),
          StreamBuilder<List<DiscoveredHost>>(
            stream: _scanner.hosts,
            initialData: const [],
            builder: (context, snapshot) {
              final hosts = snapshot.data ?? const <DiscoveredHost>[];
              if (hosts.isEmpty) {
                return AppCard(
                  child: Text(
                    S.netFoundEmpty,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.textMuted),
                  ),
                );
              }
              return Column(
                children: [
                  for (final host in hosts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(host.name),
                          subtitle: Text(
                            S.netFoundPlayers(host.players, host.maxPlayers),
                          ),
                          trailing: const Icon(Icons.login),
                          onTap: _busy
                              ? null
                              : () => _joinAt(host.address, host.port),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(S.netJoinTitle),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrimaryButton(
                  label: S.netScanButton,
                  icon: Icons.qr_code_scanner,
                  onPressed: _busy ? null : _scan,
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _address,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: S.netAddressLabel,
                    hintText: S.netAddressExample,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: S.netJoin,
                  icon: Icons.login,
                  onPressed: _busy ? null : _join,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            S.netNetworkHint,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

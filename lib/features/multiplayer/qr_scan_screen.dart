import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/strings.dart';
import 'transport/lan_transport.dart';

/// Scans the QR code of a host and returns its address, or `null`.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  bool _done = false;

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final host = hostFromCode(barcode.rawValue);
      if (host != null) {
        _done = true;
        Navigator.of(context).pop(host);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.netScanTitle)),
      body: Stack(
        alignment: Alignment.center,
        children: [
          MobileScanner(onDetect: _onDetect),
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              S.netScanHint,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// The address (IP or host name) of a Quizzy QR code, e.g. `http://192.168.43.1:47480/`.
String? hostFromCode(String? raw) {
  if (raw == null) return null;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.scheme != 'http' || uri.port != lanWebPort) return null;
  return uri.host;
}

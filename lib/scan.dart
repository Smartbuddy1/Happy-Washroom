import 'user_message.dart';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'machine_qr.dart';
import 'outlet_style.dart';
import 'ro_session.dart';
import 'outlet_error.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({required this.session, required this.site, super.key});
  final RoSession session;
  final String site;
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final code = TextEditingController(),
      ssid = TextEditingController(),
      wifi = TextEditingController();
  bool busy = false, done = false, cameraOpen = false;
  String? error;
  Map? manual;
  DateTime installed = DateTime.now();
  @override
  void dispose() {
    code.dispose();
    ssid.dispose();
    wifi.dispose();
    super.dispose();
  }

  Future<void> verify(String source, [String? detected]) async {
    if (busy) return;
    setState(() {
      cameraOpen = false;
      busy = true;
      error = null;
    });
    try {
      String? id = detected ?? code.text.trim();
      if (source == 'photo' || source == 'gallery') {
        final file = await ImagePicker().pickImage(
          source: source == 'photo' ? ImageSource.camera : ImageSource.gallery,
        );
        if (file == null) return;
        final scanner = MobileScannerController();
        try {
          id = (await scanner.analyzeImage(file.path))
              ?.barcodes
              .firstOrNull
              ?.rawValue;
        } finally {
          await scanner.dispose();
        }
        if (id == null) {
          throw const UserMessage('No QR code found in the image.');
        }
      }
      if (id.isEmpty) {
        throw const UserMessage('Enter a machine ID to continue.');
      }
      final m = verifiedManual(
        await widget.session.request(verificationPath(id)),
      );
      if (mounted) {
        setState(() {
          manual = m;
          code.text = id!;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = readableError(e));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> assign() async {
    if (busy || manual == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    final m = manual!;
    try {
      await widget.session.request(
        'machines',
        payload: {
          'name': m['machineId'],
          'ro_id': widget.session.user!['roId'],
          'type': m['machineType'] ?? 'Dispenser',
          'status': 'Inactive',
          'install_date': installed.toIso8601String().split('T').first,
          'qrToken': m['qrToken'],
          'fromQrScan': true,
          'wifiName': ssid.text,
          'wifiPassword': wifi.text,
        },
      );
      if (mounted) {
        setState(() {
          done = true;
          wifi.clear();
          ssid.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = readableError(e));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void reset() {
    setState(() {
      done = false;
      manual = null;
      error = null;
      code.clear();
      wifi.clear();
      ssid.clear();
      installed = DateTime.now();
    });
  }

  @override
  Widget build(BuildContext c) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
    children: [
      Text(
        done
            ? 'Machine assigned'
            : manual != null
            ? 'Register machine'
            : 'Scan machine',
        style: display(34, color: Colors.white),
      ),
      const SizedBox(height: 14),
      if (done) ...[
        Entry(Icons.check_circle_outline, manual!['machineId'], widget.site),
        TextButton(onPressed: reset, child: const Text('Scan another machine')),
      ] else if (manual == null) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: ColoredBox(
            color: const Color(0xff10313c),
            child: SizedBox(
              height: (MediaQuery.sizeOf(c).height * .33).clamp(150.0, 310.0),
              child: Stack(
                alignment: Alignment.center,
                fit: StackFit.expand,
                children: [
                  if (cameraOpen)
                    MobileScanner(
                      overlayBuilder: (_, _) => const IgnorePointer(
                        child: CustomPaint(painter: _ScanFrame()),
                      ),
                      errorBuilder: (_, error) => Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            error.errorCode ==
                                    MobileScannerErrorCode.permissionDenied
                                ? 'Camera access is off. Enter the machine ID below, choose a QR image, or allow camera access in Settings.'
                                : 'Camera unavailable. Choose a QR image or enter the machine ID below.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                      onDetect: (capture) {
                        final value = capture.barcodes.firstOrNull?.rawValue;
                        if (cameraOpen && value != null) {
                          verify('camera', value);
                        }
                      },
                    ),
                  if (!cameraOpen)
                    InkWell(
                      onTap: busy
                          ? null
                          : () => setState(() => cameraOpen = true),
                      child: const SizedBox.expand(),
                    ),
                  if (!cameraOpen)
                    const IgnorePointer(
                      child: CustomPaint(painter: _ScanFrame()),
                    ),
                  if (!cameraOpen)
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Open the camera to scan a machine QR code',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          children: [
            FilledButton(
              onPressed: busy
                  ? null
                  : () => setState(() => cameraOpen = !cameraOpen),
              child: Text(cameraOpen ? 'Close camera' : 'Open camera'),
            ),
            TextButton(
              onPressed: busy ? null : () => verify('gallery'),
              child: const Text('Choose QR image'),
            ),
            TextButton(
              onPressed: busy ? null : () => verify('photo'),
              child: const Text('Photograph QR code'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Theme(
          data: outletTheme(Brightness.light),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: code,
                    onSubmitted: (_) => verify('manual'),
                    decoration: InputDecoration(labelText: 'Machine ID'),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: busy ? null : () => verify('manual'),
                    child: const Text('Verify machine'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ] else ...[
        Entry(Icons.memory, manual!['machineId'], widget.site),
        const SizedBox(height: 12),
        Entry(
          Icons.calendar_today,
          'Installation date',
          MaterialLocalizations.of(c).formatMediumDate(installed),
          tap: () async {
            final date = await showDatePicker(
              context: c,
              initialDate: installed,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (date != null && mounted) setState(() => installed = date);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: ssid,
          decoration: const InputDecoration(labelText: 'Wi-Fi name · optional'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: wifi,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Wi-Fi password · optional',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy ? null : assign,
          child: const Text('Confirm assignment'),
        ),
        TextButton(onPressed: busy ? null : reset, child: const Text('Cancel')),
      ],
      if (busy) const LinearProgressIndicator(),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            error!,
            style: TextStyle(color: Theme.of(c).colorScheme.error),
          ),
        ),
    ],
  );
}

class _ScanFrame extends CustomPainter {
  const _ScanFrame();
  @override
  void paint(Canvas canvas, Size size) {
    final side = (size.shortestSide * .62);
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .45),
      width: side,
      height: side,
    );
    final pen = Paint()
      ..color = aqua
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final dx in [-1, 1]) {
      for (final dy in [-1, 1]) {
        final x = rect.center.dx + dx * side / 2,
            y = rect.center.dy + dy * side / 2;
        canvas.drawPath(
          Path()
            ..moveTo(x - dx * 17, y)
            ..lineTo(x, y)
            ..lineTo(x, y - dy * 17),
          pen,
        );
      }
    }
    canvas.drawLine(
      Offset(rect.left, rect.center.dy),
      Offset(rect.right, rect.center.dy),
      pen..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_ScanFrame old) => false;
}

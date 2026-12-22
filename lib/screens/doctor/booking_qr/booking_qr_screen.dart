import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:kivicare_clinic_admin/main.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../components/app_scaffold.dart';
import '../../../network/network_utils.dart';
import '../../../utils/empty_error_state_widget.dart';

/// English-only strings: there is no existing locale key for these
/// (adding one means editing every language file).
class BookingQrStrings {
  static const title = 'Booking QR';
  static const cardTitle = 'Scan to Book a Session with Me';
  static const copyLink = 'Copy Link';
  static const viewPage = 'View Booking Page';
  static const fullPage = 'Full Page';
  static const linkCopied = 'Link copied';
  static const cannotOpen = 'Could not open the booking page.';
  static const notAvailable = 'The QR code is not available.';
  static const notDoctor = 'The booking QR is available for doctor accounts only.';
  static const noImage = 'The QR image is not available. Use Copy Link or View Booking Page.';
}

class BookingQrData {
  final String uuid;
  final String qrUrl;
  final String qrSvg;
  final String type;
  final String name;

  const BookingQrData({required this.uuid, required this.qrUrl, required this.qrSvg, required this.type, required this.name});

  factory BookingQrData.fromJson(Map<String, dynamic> j) {
    String s(dynamic v) => v == null ? '' : (v is String ? v : v.toString());
    return BookingQrData(
      uuid: s(j['uuid']),
      qrUrl: s(j['qr_url']),
      qrSvg: s(j['qr_svg']),
      type: s(j['type']),
      name: s(j['name']),
    );
  }
}

class BookingQrScreen extends StatefulWidget {
  const BookingQrScreen({super.key});

  @override
  State<BookingQrScreen> createState() => _BookingQrScreenState();
}

class _BookingQrScreenState extends State<BookingQrScreen> {
  BookingQrData? _data;
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// GET qr/my-code (Sanctum). The server signs the link; the app never builds it.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final res = await handleResponse(await buildHttpResponse('qr/my-code'));
      final d = res is Map ? res['data'] : null;
      if (d is! Map) throw BookingQrStrings.notAvailable;
      final data = BookingQrData.fromJson(Map<String, dynamic>.from(d));
      if (data.type != 'doctor') throw BookingQrStrings.notDoctor;
      if (data.qrUrl.isEmpty && data.qrSvg.isEmpty) throw BookingQrStrings.notAvailable;
      if (!mounted) return;
      setState(() => _data = data);
    } catch (e) {
      if (!mounted) return;
      if (_data == null) {
        setState(() => _error = e.toString());
      } else {
        toast(e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copy(BookingQrData d) async {
    if (d.qrUrl.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: d.qrUrl));
    toast(BookingQrStrings.linkCopied);
  }

  Future<void> _open(BookingQrData d) async {
    final uri = Uri.tryParse(d.qrUrl);
    if (uri == null || d.qrUrl.isEmpty) {
      toast(BookingQrStrings.cannotOpen);
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) toast(BookingQrStrings.cannotOpen);
  }

  Widget _qrImage(BookingQrData d, {double size = 240}) {
    if (d.qrSvg.isEmpty) {
      return Text(BookingQrStrings.noImage, textAlign: TextAlign.center, style: secondaryTextStyle());
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: SvgPicture.string(d.qrSvg, width: size, height: size),
    );
  }

  Widget _content(BookingQrData d) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Column(
              children: [
                Text(BookingQrStrings.cardTitle, textAlign: TextAlign.center, style: boldTextStyle(size: 18)),
                if (d.name.isNotEmpty) ...[
                  4.height,
                  Text(d.name, style: secondaryTextStyle()),
                ],
                20.height,
                _qrImage(d),
                20.height,
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: d.qrUrl.isEmpty ? null : () => _copy(d),
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text(BookingQrStrings.copyLink),
                    ),
                    OutlinedButton.icon(
                      onPressed: d.qrUrl.isEmpty ? null : () => _open(d),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text(BookingQrStrings.viewPage),
                    ),
                    if (d.qrSvg.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => Get.to(() => _FullQrPage(svg: d.qrSvg, name: d.name)),
                        icon: const Icon(Icons.fullscreen, size: 18),
                        label: const Text(BookingQrStrings.fullPage),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    final data = _data;
    if (_loading && data == null) return const Center(child: CircularProgressIndicator());
    if (data == null) {
      return NoDataWidget(
        title: _error.isEmpty ? BookingQrStrings.notAvailable : _error,
        retryText: locale.value.reload,
        imageWidget: const ErrorStateWidget(),
        onRetry: _load,
      );
    }
    return _content(data);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffoldNew(
      appBartitleText: BookingQrStrings.title,
      appBarVerticalSize: Get.height * 0.12,
      body: _body(),
    );
  }
}

class _FullQrPage extends StatelessWidget {
  final String svg;
  final String name;

  const _FullQrPage({required this.svg, required this.name});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: Text(name.isEmpty ? BookingQrStrings.title : name),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SvgPicture.string(svg, fit: BoxFit.contain),
        ),
      ),
    );
  }
}
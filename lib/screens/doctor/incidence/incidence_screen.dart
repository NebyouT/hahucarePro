import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:kivicare_clinic_admin/main.dart';
import 'package:nb_utils/nb_utils.dart';

import '../../../api/core_apis.dart';
import '../../../components/app_scaffold.dart';
import '../../../utils/empty_error_state_widget.dart';
import 'add_incidence_sheet.dart';
import 'incidence_model.dart';

/// English-only strings: there is no existing locale key for these
/// (adding one means editing every language file).
class IncidenceStrings {
  static const title = 'Incidence Report';
  static const all = 'All';
  static const open = 'Open';
  static const closed = 'Closed';
  static const rejected = 'Rejected';
  static const close = 'Close';
  static const closeTitle = 'Close incidence';
  static const closeMessage = 'Do you want to close this incidence report?';
  static const noItems = 'No incidence reports found';
  static const loadMore = 'Load more';
  static const addTitle = 'Report an incidence';
  static const fieldTitle = 'Title';
  static const fieldEmail = 'Email';
  static const fieldPhone = 'Phone number';
  static const fieldDescription = 'Description';
  static const attachImage = 'Attach image (optional)';
  static const submit = 'Submit';
  static const required = 'This field is required';
  static const invalidEmail = 'Enter a valid email address';
  static const selectCountryCode = 'Select a country code';
}

class IncidenceScreen extends StatefulWidget {
  const IncidenceScreen({super.key});

  @override
  State<IncidenceScreen> createState() => _IncidenceScreenState();
}

class _IncidenceScreenState extends State<IncidenceScreen> {
  final List<IncidenceData> _items = [];
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String _error = '';

  /// 0 = all, 1 = open, 2 = closed, 3 = rejected
  int _filter = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = '';
      });
    } else {
      setState(() => _loadingMore = true);
    }
    try {
      final result = await CoreServiceApis.getIncidenceList(page: reset ? 1 : _page + 1);
      if (!mounted) return;
      setState(() {
        if (reset) {
          _items.clear();
          _page = 1;
        } else {
          _page += 1;
        }
        _items.addAll(result.items);
        _hasMore = result.hasMore;
      });
    } catch (e) {
      if (!mounted) return;
      if (reset) {
        setState(() => _error = e.toString());
      } else {
        toast(e.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _openAdd() async {
    final created = await Get.bottomSheet<bool>(const AddIncidenceSheet(), isScrollControlled: true);
    if (created == true) _load(reset: true);
  }

  Future<void> _close(IncidenceData item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(IncidenceStrings.closeTitle),
        content: const Text(IncidenceStrings.closeMessage),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(locale.value.cancel)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text(IncidenceStrings.close)),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final res = await CoreServiceApis.closeIncidence(id: item.id);
      toast(res.message);
      await _load(reset: true);
    } catch (e) {
      toast(e.toString());
    }
  }

  String _statusLabel(int type) {
    switch (type) {
      case 2:
        return IncidenceStrings.closed;
      case 3:
        return IncidenceStrings.rejected;
      default:
        return IncidenceStrings.open;
    }
  }

  Color _statusColor(int type) {
    switch (type) {
      case 2:
        return Colors.green;
      case 3:
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  Widget _filters() {
    final labels = <int, String>{
      0: IncidenceStrings.all,
      1: IncidenceStrings.open,
      2: IncidenceStrings.closed,
      3: IncidenceStrings.rejected,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: labels.entries
            .map((e) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: _filter == e.key,
                    onSelected: (_) => setState(() => _filter = e.key),
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _card(IncidenceData item) {
    final theme = Theme.of(context);
    final color = _statusColor(item.incidentType);
    final date = item.createdAt.length >= 10 ? item.createdAt.substring(0, 10) : item.createdAt;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(item.title, style: boldTextStyle(size: 15))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                child: Text(_statusLabel(item.incidentType), style: boldTextStyle(size: 12, color: color)),
              ),
            ],
          ),
          8.height,
          Text(item.description, style: primaryTextStyle(size: 13)),
          if (item.fileUrl.isNotEmpty) ...[
            10.height,
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                item.fileUrl,
                height: 120,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ],
          if (item.reply.isNotEmpty) ...[
            10.height,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(8),
                border: Border(left: BorderSide(color: theme.colorScheme.primary, width: 3)),
              ),
              child: Text(item.reply, style: primaryTextStyle(size: 13)),
            ),
          ],
          10.height,
          Row(
            children: [
              const Icon(Icons.access_time, size: 14),
              4.width,
              Text(date, style: secondaryTextStyle(size: 12)),
              const Spacer(),
              if (item.incidentType == 1)
                OutlinedButton(onPressed: () => _close(item), child: const Text(IncidenceStrings.close)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error.isNotEmpty && _items.isEmpty) {
      return NoDataWidget(
        title: _error,
        retryText: locale.value.reload,
        imageWidget: const ErrorStateWidget(),
        onRetry: () => _load(reset: true),
      );
    }
    final visible = _filter == 0 ? _items : _items.where((e) => e.incidentType == _filter).toList();
    final children = <Widget>[];
    if (visible.isEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 48),
        child: NoDataWidget(title: IncidenceStrings.noItems, imageWidget: const EmptyStateWidget()),
      ));
    } else {
      children.addAll(visible.map(_card));
    }
    if (_hasMore) {
      children.add(Center(
        child: _loadingMore
            ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())
            : TextButton(onPressed: () => _load(reset: false), child: const Text(IncidenceStrings.loadMore)),
      ));
    }
    return Column(
      children: [
        _filters(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: children,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffoldNew(
      appBartitleText: IncidenceStrings.title,
      appBarVerticalSize: Get.height * 0.12,
      actions: [
        IconButton(
          onPressed: _openAdd,
          icon: const Icon(Icons.add_circle_outline_rounded, size: 28, color: Colors.white),
        ).paddingOnly(right: 8),
      ],
      body: _body(),
    );
  }
}
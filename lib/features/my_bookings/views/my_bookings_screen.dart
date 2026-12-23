import '../../../core/utils/localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ist_time.dart';
import '../../../models/booking.dart';
import '../../../shared/widgets/ticket_divider.dart';
import '../viewmodels/my_bookings_view_model.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final _phone = TextEditingController();
  late final AppLifecycleListener _lifecycle;
  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: context.read<MyBookingsViewModel>().updateDepartures,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<MyBookingsViewModel>();
    final busy = model.pending != null;
    final bookings = model.items;
    void search() {
      FocusScope.of(context).unfocus();
      model.lookup(_phone.text);
    }

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: widget.embedded
            ? null
            : AppBar(title: Text(l10n(context).myBookings)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 1 + (bookings?.length ?? 0),
                itemBuilder: (context, index) {
                  if (index > 0) return _BookingTicket(bookings![index - 1]);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n(context).lookupHelp,
                        style: const TextStyle(color: AppTheme.muted),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.search,
                        enabled: !busy,
                        enableSuggestions: false,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: l10n(context).phone,
                          prefixIcon: const Icon(Icons.phone_outlined),
                        ),
                        onChanged: (_) => model.clear(),
                        onSubmitted: (_) => search(),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: busy || model.loading ? null : search,
                        child: Text(
                          model.loading
                              ? l10n(context).searching
                              : model.error != null && model.failedId == null
                              ? l10n(context).retry
                              : l10n(context).findBookings,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (model.loading)
                        LinearProgressIndicator(
                          semanticsLabel: l10n(context).searchingBookings,
                        ),
                      if (model.error != null && model.failedId == null)
                        _ErrorMessage(errorText(context, model.error!)),
                      if (bookings != null && bookings.isEmpty)
                        Text(l10n(context).noBookings),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookingTicket extends StatelessWidget {
  const _BookingTicket(this.booking);
  final Booking booking;

  DateTime get _time => booking.departureUtc.add(IstTime.offset);
  String _date(BuildContext context) =>
      DateFormat('EEE, d MMM y', localeOf(context)).format(_time);
  String _departure(BuildContext context) =>
      "${DateFormat('h:mm a', localeOf(context)).format(_time)} IST";
  String _seats(BuildContext context) =>
      "${booking.seats} ${booking.seats == 1 ? l10n(context).seat : l10n(context).seatPlural}";

  Future<void> _confirm(BuildContext context, MyBookingsViewModel model) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n(context).cancelQuestion(booking.id)),
        content: Text(
          l10n(context).release(
            _seats(context),
            place(context, booking.route.origin),
            place(context, booking.route.destination),
            _date(context),
            _departure(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n(context).keepBooking),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n(context).confirmCancellation),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) await model.cancel(booking);
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<MyBookingsViewModel>();
    final cancelled = booking.status == BookingStatus.cancelled;
    final failed = model.failedId == booking.id;

    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: AppTheme.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 14,
                  children: [
                    Text(
                      l10n(context).reference(booking.id),
                      style: const TextStyle(color: AppTheme.muted),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        cancelled
                            ? l10n(context).cancelled
                            : l10n(context).confirmed,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: cancelled ? AppTheme.muted : colors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  l10n(context).routeTo(
                    place(context, booking.route.origin),
                    place(context, booking.route.destination),
                  ),
                  style: AppTheme.heading.copyWith(fontSize: 20),
                ),
                Text(_date(context)),
              ],
            ),
          ),
          const TicketDivider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 16,
                  children: [
                    Text(
                      _departure(context),
                      style: AppTheme.heading.copyWith(fontSize: 18),
                    ),
                    Text(_seats(context)),
                  ],
                ),
                if (model.pending == booking.id)
                  LinearProgressIndicator(
                    semanticsLabel: l10n(context).cancelling,
                  ),
                if (failed)
                  _ErrorMessage(
                    l10n(
                      context,
                    ).cancelFailed(errorText(context, model.error!)),
                  ),
                if (!cancelled) ...[
                  const SizedBox(height: 12),
                  if (model.departed(booking))
                    Text(l10n(context).cancelUnavailable)
                  else
                    OutlinedButton(
                      onPressed: model.pending == null
                          ? () => _confirm(context, model)
                          : null,
                      child: Text(
                        failed
                            ? l10n(context).retryCancellation
                            : l10n(context).cancelBooking,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

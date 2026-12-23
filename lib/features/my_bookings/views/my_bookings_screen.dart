import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ist_time.dart';
import '../../../models/booking.dart';
import '../../../shared/widgets/ticket_divider.dart';
import '../viewmodels/my_bookings_view_model.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});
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
        appBar: AppBar(title: const Text('My Bookings')),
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
                      const Text(
                        'Use the phone number entered when booking. This demo does not verify ownership.',
                        style: TextStyle(color: AppTheme.muted),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.search,
                        enabled: !busy,
                        enableSuggestions: false,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Phone number',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                        onChanged: (_) => model.clear(),
                        onSubmitted: (_) => search(),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: busy || model.loading ? null : search,
                        child: Text(
                          model.loading
                              ? 'Searching...'
                              : model.error != null && model.failedId == null
                              ? 'Retry'
                              : 'Find bookings',
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (model.loading)
                        const LinearProgressIndicator(
                          semanticsLabel: 'Searching for bookings',
                        ),
                      if (model.error != null && model.failedId == null)
                        _ErrorMessage(model.error!.message),
                      if (bookings != null && bookings.isEmpty)
                        const Text('No bookings found for this number.'),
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
  String get _date => DateFormat('EEE, d MMM y', 'en_US').format(_time);
  String get _departure => "${DateFormat('h:mm a', 'en_US').format(_time)} IST";
  String get _seats =>
      "${booking.seats} ${booking.seats == 1 ? 'seat' : 'seats'}";

  Future<void> _confirm(BuildContext context, MyBookingsViewModel model) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('Cancel booking ${booking.id}?'),
        content: Text(
          'Release $_seats for ${booking.route.origin} to ${booking.route.destination} on $_date at $_departure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm cancellation'),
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
                      'Reference ${booking.id}',
                      style: const TextStyle(color: AppTheme.muted),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        cancelled ? 'Cancelled' : 'Confirmed',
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
                  '${booking.route.origin} to ${booking.route.destination}',
                  style: AppTheme.heading.copyWith(fontSize: 20),
                ),
                Text(_date),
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
                      _departure,
                      style: AppTheme.heading.copyWith(fontSize: 18),
                    ),
                    Text(_seats),
                  ],
                ),
                if (model.pending == booking.id)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Cancelling booking',
                  ),
                if (failed)
                  _ErrorMessage('Cancellation failed. ${model.error!.message}'),
                if (!cancelled) ...[
                  const SizedBox(height: 12),
                  if (model.departed(booking))
                    const Text(
                      'Cancellation unavailable. This shuttle has departed.',
                    )
                  else
                    OutlinedButton(
                      onPressed: model.pending == null
                          ? () => _confirm(context, model)
                          : null,
                      child: Text(
                        failed ? 'Retry cancellation' : 'Cancel booking',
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

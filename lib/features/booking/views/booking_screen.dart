import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/shuttle_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/booking_validator.dart';
import '../../../core/utils/ist_time.dart';
import '../../../models/shuttle_route.dart';
import '../viewmodels/booking_view_model.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.route});
  final ShuttleRoute route;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? _validate(String? input, String Function(String) validate) {
    try {
      validate(input ?? '');
      return null;
    } on ShuttleException catch (e) {
      return e.message;
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final result = await context.read<BookingViewModel>().submit(
      _name.text,
      _phone.text,
    );
    if (mounted && result != null) context.pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<BookingViewModel>();
    final trip = model.trip;
    final colors = Theme.of(context).colorScheme;
    final date = trip.departureUtc.add(IstTime.offset);
    final error = model.unresolved
        ? model.failure
        : model.departed
        ? ShuttleException.departed
        : trip.isFull
        ? ShuttleException.insufficientSeats
        : model.failure;
    InputDecoration field(String label, IconData icon) => InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      errorMaxLines: 5,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF848980)),
      ),
    );
    return PopScope(
      canPop: !model.locked,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          title: const Text('Book seats', style: AppTheme.heading),
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const BackButtonIcon(),
            onPressed: model.locked ? null : () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.directions_bus_outlined,
                                  color: colors.secondary,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Pilgrim Shuttle',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '${widget.route.origin} \u2192 ${widget.route.destination}',
                              style: AppTheme.heading.copyWith(
                                fontSize: 22,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Divider(color: colors.secondary),
                            const SizedBox(height: 6),
                            Text(
                              "${DateFormat('EEE, d MMM y  \u00b7  h:mm a', 'en_US').format(date)} IST",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Semantics(
                        header: true,
                        child: Text(
                          'Passenger details',
                          style: AppTheme.heading.copyWith(fontSize: 21),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _name,
                        readOnly: model.locked,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: field('Full name', Icons.person_outline),
                        validator: (v) => _validate(v, BookingValidator.name),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _phone,
                        readOnly: model.locked,
                        keyboardType: TextInputType.phone,
                        decoration: field('Phone number', Icons.phone_outlined)
                            .copyWith(
                              helperText:
                                  'Outside India, include + and your country code.',
                              helperMaxLines: 4,
                            ),
                        validator: (v) => _validate(v, BookingValidator.phone),
                      ),
                      const SizedBox(height: 22),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Seats',
                                style: AppTheme.heading.copyWith(fontSize: 20),
                              ),
                              Text(
                                'Up to ${trip.remainingSeats} per selection',
                                style: const TextStyle(color: AppTheme.muted),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton.outlined(
                                tooltip: 'Remove seat',
                                onPressed:
                                    !model.locked &&
                                        model.canSubmit &&
                                        model.quantity > 1
                                    ? () => model.changeSeats(-1)
                                    : null,
                                icon: const Icon(Icons.remove),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    '${model.quantity}',
                                    semanticsLabel:
                                        '${model.quantity} selected',
                                    style: AppTheme.heading.copyWith(
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton.filled(
                                tooltip: 'Add seat',
                                onPressed:
                                    !model.locked &&
                                        model.canSubmit &&
                                        model.quantity < trip.remainingSeats
                                    ? () => model.changeSeats(1)
                                    : null,
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 18),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              error == ShuttleException.insufficientSeats
                                  ? 'Availability changed. Reduce the seat count or return to departures and refresh.'
                                  : error.message,
                              style: TextStyle(
                                color: colors.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: model.canSubmit ? _submit : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            model.busy
                                ? (model.unresolved
                                      ? 'Checking reservation...'
                                      : 'Reserving seats...')
                                : model.unresolved
                                ? 'Check reservation'
                                : error == null
                                ? 'Confirm booking'
                                : 'Retry booking',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      if (model.busy) const LinearProgressIndicator(),
                      const SizedBox(height: 12),
                      const Text(
                        'Demo booking only. No travel ticket will be issued.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

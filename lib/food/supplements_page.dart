import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../progress/profile_page.dart';
import '../progress/training.dart';
import '../prompt.dart';
import '../theme.dart';
import '../toast.dart';
import 'supplements.dart';

/// What is worth taking, and the cheapest of the prices the user has seen.
class SupplementsPage extends StatelessWidget {
  const SupplementsPage({super.key, required this.store});

  final TrainingStore store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('Supplements')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final profile = store.profile;
          if (profile == null) {
            return Prompt(
              title: 'Only what you need',
              message: 'Your weight and diet decide what is worth buying.',
              action: 'Add your details',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProfilePage(store: store),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Jijenge.yellow,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Talk to a doctor first if you are pregnant or '
                  'breastfeeding, take medicine, or have a kidney, heart or '
                  'other health condition.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: Jijenge.onYellow),
                ),
              ),
              for (final s in Supplement.values)
                ..._section(context, s, profile),
              const SizedBox(height: 28),
              Text(
                'Food, sleep and steady training matter far more than any of '
                'these. Amino acid drinks add little once you eat enough '
                'protein. If you compete in tested sport, buy batches marked '
                'Informed Sport or NSF Certified for Sport.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    Supplement supplement,
    BodyProfile profile,
  ) {
    final text = Theme.of(context).textTheme;
    final daily = supplement.dailyGrams(profile);
    final offers =
        store.offers.where((o) => o.supplement == supplement).toList()
          ..sort((a, b) => a.costOf(1).compareTo(b.costOf(1)));
    final dates = MaterialLocalizations.of(context);
    return [
      const SizedBox(height: 26),
      Text(supplement.label, style: text.titleLarge),
      const SizedBox(height: 6),
      Text(supplement.amount(profile), style: text.titleMedium),
      const SizedBox(height: 4),
      Text(supplement.why(profile), style: text.bodyLarge),
      if (offers.isNotEmpty) const SizedBox(height: 10),
      for (final (i, offer) in offers.indexed) ...[
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      i == 0 && offers.length > 1
                          ? '${offer.shop}, cheapest'
                          : offer.shop,
                      style: text.titleMedium,
                    ),
                    Text(
                      '${_money(offer.price)} for ${_plain(offer.packGrams)} g, '
                      'seen ${dates.formatShortDate(offer.seen)}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${_money(offer.costOf(daily))} a day',
                style: text.titleMedium,
              ),
              IconButton(
                icon: const Icon(LucideIcons.x, size: 20),
                tooltip: 'Remove ${offer.shop}',
                onPressed: () {
                  store.removeOffer(offer);
                  showToast(
                    context,
                    'Price removed',
                    action: 'Undo',
                    onAction: () => store.addOffer(offer, store.currency),
                  );
                },
              ),
            ],
          ),
        ),
      ],
      if (supplement.priced) ...[
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(LucideIcons.plus, size: 20),
            label: const Text('Add a price you have seen'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => _OfferSheet(store, supplement),
            ),
          ),
        ),
        if (offers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              supplement == Supplement.protein
                  ? 'Compared for ${daily.round()} g of protein a day.'
                  : 'Compared for ${daily.round()} g a day.',
              style: text.bodySmall,
            ),
          ),
      ],
    ];
  }

  String _money(double value) {
    final digits = value >= 100
        ? value.round().toString()
        : value.toStringAsFixed(2);
    return '${store.currency} $digits'.trim();
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : '$v';
}

class _OfferSheet extends StatefulWidget {
  const _OfferSheet(this.store, this.supplement);

  final TrainingStore store;
  final Supplement supplement;

  @override
  State<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends State<_OfferSheet> {
  final _form = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _price = TextEditingController();
  final _pack = TextEditingController();
  final _strength = TextEditingController();
  late final _currency = TextEditingController(text: widget.store.currency);

  @override
  void dispose() {
    for (final c in [_shop, _price, _pack, _strength, _currency]) {
      c.dispose();
    }
    super.dispose();
  }

  static double? _read(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceFirst(',', '.'));

  Widget _number(
    TextEditingController controller,
    String label,
    String? unit,
    double low,
    double high,
  ) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
    decoration: InputDecoration(labelText: label, suffixText: unit),
    validator: (_) {
      final v = _read(controller);
      return v == null || v < low || v > high
          ? 'Enter ${SupplementsPage._plain(low)} to ${high.round()}'
          : null;
    },
  );

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.addOffer(
      Offer(
        supplement: widget.supplement,
        shop: _shop.text.trim(),
        price: _read(_price)!,
        packGrams: _read(_pack)!,
        strength: widget.supplement == Supplement.protein
            ? _read(_strength)! / 100
            : 1,
        seen: widget.store.now(),
      ),
      _currency.text.trim(),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Every price shares one currency, so they stay comparable.
    final fixed = widget.store.offers.isNotEmpty;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(
                widget.supplement.label,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              TextFormField(
                controller: _shop,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [LengthLimitingTextInputFormatter(40)],
                decoration: const InputDecoration(labelText: 'Shop'),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Enter the shop name' : null,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _currency,
                      enabled: !fixed,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [LengthLimitingTextInputFormatter(5)],
                      decoration: const InputDecoration(labelText: 'Currency'),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: _number(_price, 'Price', null, 0.01, 10000000),
                  ),
                ],
              ),
              _number(_pack, 'Pack size', 'g', 1, 25000),
              if (widget.supplement == Supplement.protein)
                _number(
                  _strength,
                  'Protein per 100 g, on the label',
                  'g',
                  10,
                  100,
                ),
              FilledButton(onPressed: _save, child: const Text('Add price')),
            ],
          ),
        ),
      ),
    );
  }
}

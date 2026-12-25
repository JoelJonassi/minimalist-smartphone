import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'design_system.dart';

/// Replace these URLs with your own live Stripe Payment Links and PayPal.me link.
const kStripeCard3Url = 'https://buy.stripe.com/test_seasonlauncher_3';
const kStripeCard5Url = 'https://buy.stripe.com/test_seasonlauncher_5';
const kStripeCard10Url = 'https://buy.stripe.com/test_seasonlauncher_10';
const kStripeCardCustomUrl =
    'https://buy.stripe.com/test_seasonlauncher_custom';
const kPayPalUrl = 'https://paypal.me/seasonlauncher';
const kBuyMeACoffeeUrl = 'https://buymeacoffee.com/seasonlauncher';

class SupportPage extends StatefulWidget {
  const SupportPage({super.key, required this.accent, required this.onOpenUrl});

  final Color accent;
  final ValueChanged<String> onOpenUrl;

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  String _selectedStripeAmount = '5';

  String get _stripeUrl {
    switch (_selectedStripeAmount) {
      case '3':
        return kStripeCard3Url;
      case '10':
        return kStripeCard10Url;
      case 'custom':
        return kStripeCardCustomUrl;
      case '5':
      default:
        return kStripeCard5Url;
    }
  }

  Widget _methodCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? footer,
    bool outlined = false,
  }) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: dCard(
      outlined: outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    dText(title, size: 17, weight: FontWeight.w700),
                    const SizedBox(height: 2),
                    dText(subtitle, size: 13, color: kMuted),
                  ],
                ),
              ),
              const Icon(Icons.open_in_new, color: Colors.white, size: 18),
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 14), footer],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return DesignScreen(
      title: 'Support',
      bottom: OutlinedButton.icon(
        onPressed: () {
          Clipboard.setData(const ClipboardData(text: kPayPalUrl));
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('PayPal donation link copied'),
              duration: Duration(seconds: 2),
            ),
          );
        },
        icon: const Icon(Icons.copy, size: 17),
        label: const Text('Copy PayPal link'),
      ),
      children: [
        const SizedBox(height: 4),
        dText(
          'Keep Minimalist Smartphone free & independent.',
          size: 28,
          weight: FontWeight.w800,
          height: 1.2,
        ),
        dText(
          'No ads, no tracking, no subscriptions. If this launcher brings calm to your day, you can support ongoing development with a card or PayPal donation.',
          size: 15,
          color: kMuted,
        ),
        _methodCard(
          icon: Icons.credit_card,
          title: 'Donate by Card (Stripe)',
          subtitle: 'Visa, Mastercard, Apple Pay & Google Pay',
          outlined: true,
          onTap: () => widget.onOpenUrl(_stripeUrl),
          footer: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    const [
                      ('3', '\$3'),
                      ('5', '\$5'),
                      ('10', '\$10'),
                      ('custom', 'Custom'),
                    ].map((opt) {
                      final selected = _selectedStripeAmount == opt.$1;
                      return ChoiceChip(
                        label: Text(opt.$2),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedStripeAmount = opt.$1),
                        selectedColor: Colors.white,
                        backgroundColor: kSheet,
                        labelStyle: TextStyle(
                          color: selected ? Colors.black : Colors.white,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        side: BorderSide(
                          color: selected
                              ? Colors.white
                              : const Color(0xFF4A4A4A),
                        ),
                        shape: const StadiumBorder(),
                        showCheckmark: false,
                      );
                    }).toList(),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => widget.onOpenUrl(_stripeUrl),
                icon: const Icon(Icons.lock_outline, size: 16),
                label: Text(
                  _selectedStripeAmount == 'custom'
                      ? 'Continue with Stripe'
                      : 'Donate \$$_selectedStripeAmount with Stripe',
                ),
              ),
            ],
          ),
        ),
        _methodCard(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Donate with PayPal',
          subtitle: 'Fast one-time or recurring tip via PayPal',
          onTap: () => widget.onOpenUrl(kPayPalUrl),
        ),
        _methodCard(
          icon: Icons.coffee_outlined,
          title: 'Buy Me a Coffee',
          subtitle: 'Quick coffee tip for late-night updates',
          onTap: () => widget.onOpenUrl(kBuyMeACoffeeUrl),
        ),
        dText(
          'Payments are processed securely by Stripe or PayPal in your browser.',
          size: 12,
          color: kMuted,
          align: TextAlign.center,
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Replace these URLs with your own live Stripe Payment Links and PayPal.me link.
const kStripeCard3Url = 'https://buy.stripe.com/test_seasonlauncher_3';
const kStripeCard5Url = 'https://buy.stripe.com/test_seasonlauncher_5';
const kStripeCard10Url = 'https://buy.stripe.com/test_seasonlauncher_10';
const kStripeCardCustomUrl = 'https://buy.stripe.com/test_seasonlauncher_custom';
const kPayPalUrl = 'https://paypal.me/seasonlauncher';
const kBuyMeACoffeeUrl = 'https://buymeacoffee.com/seasonlauncher';

class SupportPage extends StatefulWidget {
  const SupportPage({
    super.key,
    required this.accent,
    required this.onOpenUrl,
  });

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
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xff121212),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: widget.accent, size: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w400),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(color: Colors.white60, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.open_in_new, color: Colors.white54, size: 18),
                ],
              ),
              if (footer != null) ...[
                const SizedBox(height: 14),
                footer,
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text('Support the project', style: TextStyle(fontWeight: FontWeight.w300, fontSize: 22)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
        children: [
          Icon(Icons.favorite_border, color: widget.accent, size: 40),
          const SizedBox(height: 14),
          const Text(
            'Keep Season Launcher free & independent.',
            style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w300),
          ),
          const SizedBox(height: 10),
          const Text(
            'No ads, no tracking, no subscriptions. If this launcher brings calm to your day, you can support ongoing development with a card or PayPal donation.',
            style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.5, fontWeight: FontWeight.w300),
          ),
          const SizedBox(height: 24),
          _methodCard(
            icon: Icons.credit_card,
            title: 'Donate by Card (Stripe)',
            subtitle: 'Visa, Mastercard, Apple Pay & Google Pay via Stripe Checkout',
            onTap: () => widget.onOpenUrl(_stripeUrl),
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    ('3', '\$3'),
                    ('5', '\$5'),
                    ('10', '\$10'),
                    ('custom', 'Custom'),
                  ].map((opt) {
                    final selected = _selectedStripeAmount == opt.$1;
                    return ChoiceChip(
                      label: Text(opt.$2),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedStripeAmount = opt.$1),
                      selectedColor: Colors.white,
                      backgroundColor: const Color(0xff1d1d1d),
                      labelStyle: TextStyle(
                        color: selected ? Colors.black : Colors.white70,
                        fontWeight: selected ? FontWeight.w500 : FontWeight.w300,
                      ),
                      side: BorderSide(color: selected ? Colors.white : Colors.white24),
                      showCheckmark: false,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => widget.onOpenUrl(_stripeUrl),
                    icon: const Icon(Icons.lock_outline, size: 16),
                    label: Text(
                      _selectedStripeAmount == 'custom'
                          ? 'Continue with Stripe'
                          : 'Donate \$$_selectedStripeAmount with Stripe',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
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
          const SizedBox(height: 4),
          OutlinedButton.icon(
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
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white70,
              side: const BorderSide(color: Colors.white24),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Payments are processed securely by Stripe or PayPal in your browser.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w300),
          ),
        ],
      ),
    );
  }
}

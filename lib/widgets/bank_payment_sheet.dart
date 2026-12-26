import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/payment_methods.dart';
import '../core/widgets/gradient_button.dart';
import '../utils/formatters.dart';

/// Result returned when a customer confirms an ABA or ACLEDA bank transfer.
class BankPaymentResult {
  final String reference;
  final KhqrCurrency currency;

  const BankPaymentResult({
    required this.reference,
    this.currency = KhqrCurrency.usd,
  });
}

/// Interactive scannable KHQR / bank transfer modal for ABA Bank and ACLEDA Bank checkout.
class BankPaymentDialog extends StatefulWidget {
  final PaymentMethodOption method;
  final double amountUsd;
  final String pendingReference;

  const BankPaymentDialog({
    super.key,
    required this.method,
    required this.amountUsd,
    required this.pendingReference,
  });

  static Future<BankPaymentResult?> show(
    BuildContext context, {
    required PaymentMethodOption method,
    required double amountUsd,
    required String pendingReference,
  }) {
    return showDialog<BankPaymentResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BankPaymentDialog(
        method: method,
        amountUsd: amountUsd,
        pendingReference: pendingReference,
      ),
    );
  }

  @override
  State<BankPaymentDialog> createState() => _BankPaymentDialogState();
}

class _BankPaymentDialogState extends State<BankPaymentDialog> {
  static const int _sessionDurationSeconds = 15 * 60; // 15 minutes

  late final TextEditingController _refController;
  KhqrCurrency _currency = KhqrCurrency.usd;
  Timer? _countdownTimer;
  int _secondsRemaining = _sessionDurationSeconds;
  String? _refError;

  @override
  void initState() {
    super.initState();
    _refController = TextEditingController(text: widget.pendingReference);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        _countdownTimer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _refController.dispose();
    super.dispose();
  }

  String get _formattedTimer {
    final mins = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final secs = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  bool get _isExpired => _secondsRemaining <= 0;

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied: $value')),
    );
  }

  void _confirmPayment() {
    final cleaned = _refController.text.trim().toUpperCase();
    if (cleaned.length < 4) {
      setState(() {
        _refError = 'Please enter a valid transfer reference (min 4 chars).';
      });
      return;
    }
    Navigator.of(context).pop(
      BankPaymentResult(reference: cleaned, currency: _currency),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isKhr = _currency == KhqrCurrency.khr;
    final khrFormatted = PaymentMethods.formatKhr(widget.amountUsd);
    final usdFormatted = Formatters.currency(widget.amountUsd);
    final exactCopyAmount = isKhr
        ? PaymentMethods.toKhrAmount(widget.amountUsd).toString()
        : widget.amountUsd.toStringAsFixed(2);
    final payload = PaymentMethods.buildKhqrPayload(
      method: widget.method,
      amountUsd: widget.amountUsd,
      reference: widget.pendingReference,
      currency: _currency,
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with bank badge and live 15-minute session timer
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: widget.method.primaryColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.method.shortCode,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.method.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.ink(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              Icons.timer_outlined,
                              size: 13,
                              color: _isExpired
                                  ? AppColors.error
                                  : AppColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _isExpired
                                    ? 'Session expired — refresh to continue'
                                    : 'Valid for $_formattedTimer',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _isExpired
                                      ? AppColors.error
                                      : AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // USD / KHR Currency Switcher
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.bg(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outline(context)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _currencyTab(
                        label: 'USD (\$)',
                        selected: !isKhr,
                        onTap: () =>
                            setState(() => _currency = KhqrCurrency.usd),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _currencyTab(
                        label: 'KHR (៛)',
                        selected: isKhr,
                        onTap: () =>
                            setState(() => _currency = KhqrCurrency.khr),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Authentic KHQR Branded Card with Real Scannable QR Code
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: widget.method.primaryColor.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE1232E),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(18),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'KHQR',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.2,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isKhr ? 'KHR' : 'USD',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                      child: Column(
                        children: [
                          Text(
                            widget.method.accountName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isKhr ? khrFormatted : usdFormatted,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 26,
                              color: widget.method.primaryColor,
                            ),
                          ),
                          Text(
                            isKhr ? '≈ $usdFormatted' : '≈ $khrFormatted',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: 192,
                            height: 192,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                QrImageView(
                                  data: payload,
                                  version: QrVersions.auto,
                                  size: 192,
                                  backgroundColor: Colors.white,
                                  errorCorrectionLevel: QrErrorCorrectLevel.H,
                                  eyeStyle: const QrEyeStyle(
                                    eyeShape: QrEyeShape.square,
                                    color: AppColors.textPrimary,
                                  ),
                                  dataModuleStyle: const QrDataModuleStyle(
                                    dataModuleShape: QrDataModuleShape.square,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: widget.method.primaryColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    widget.method.shortCode == 'ABA'
                                        ? 'ABA'
                                        : 'AC',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 3-Step Quick Guide
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.tint(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _stepBadge('1', 'Scan QR'),
                    const Icon(Icons.chevron_right_rounded,
                        size: 16, color: AppColors.primary),
                    _stepBadge('2', 'Pay exact'),
                    const Icon(Icons.chevron_right_rounded,
                        size: 16, color: AppColors.primary),
                    _stepBadge('3', 'Confirm ref'),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Copyable Merchant & Amount Details
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bg(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outline(context)),
                ),
                child: Column(
                  children: [
                    _accountCopyRow(
                      label: 'Exact Amount',
                      value: isKhr ? khrFormatted : usdFormatted,
                      onCopy: () => _copy('Amount', exactCopyAmount),
                    ),
                    const Divider(height: 12),
                    _accountCopyRow(
                      label: 'Account No.',
                      value: widget.method.accountNumber,
                      onCopy: () =>
                          _copy('Account number', widget.method.accountNumber),
                    ),
                    const Divider(height: 12),
                    _accountCopyRow(
                      label: 'KHQR ID',
                      value: widget.method.khqrId,
                      onCopy: () => _copy('KHQR ID', widget.method.khqrId),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Transfer Reference Input with Validation
              TextField(
                controller: _refController,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) {
                  if (_refError != null) setState(() => _refError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Transfer Reference / Receipt No.',
                  hintText: 'Enter ABA or ACLEDA transaction ID',
                  errorText: _refError,
                  prefixIcon: const Icon(Icons.receipt_outlined),
                ),
              ),
              const SizedBox(height: 10),

              // Verification Transparency Notice
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Order will enter Awaiting Verification until our team confirms your bank transfer.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted(context),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              GradientButton(
                label: 'I Have Completed Payment',
                icon: Icons.verified_outlined,
                onPressed: _isExpired ? null : _confirmPayment,
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () => _copy('KHQR payload', payload),
                    icon: const Icon(Icons.qr_code_rounded, size: 16),
                    label: const Text('Copy KHQR'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _currencyTab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? widget.method.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : AppColors.muted(context),
          ),
        ),
      ),
    );
  }

  Widget _stepBadge(String num, String label) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              num,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountCopyRow({
    required String label,
    required String value,
    required VoidCallback onCopy,
  }) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.muted(context),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: AppColors.ink(context),
            ),
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: onCopy,
          borderRadius: BorderRadius.circular(8),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(
              Icons.copy_rounded,
              size: 16,
              color: AppColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/payment_methods.dart';
import '../core/widgets/gradient_button.dart';
import '../utils/formatters.dart';

/// Result returned when a customer confirms an ABA or ACLEDA bank transfer.
class BankPaymentResult {
  final String reference;

  const BankPaymentResult({required this.reference});
}

/// Interactive KHQR / bank transfer modal for ABA Bank and ACLEDA Bank checkout.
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
  late final TextEditingController _refController;

  @override
  void initState() {
    super.initState();
    _refController = TextEditingController(text: widget.pendingReference);
  }

  @override
  void dispose() {
    _refController.dispose();
    super.dispose();
  }

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied: $value')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final khrAmount = NumberFormat('#,###').format(
      (widget.amountUsd * PaymentMethods.khrPerUsd).round(),
    );
    final payload = PaymentMethods.buildKhqrPayload(
      method: widget.method,
      amountUsd: widget.amountUsd,
      reference: widget.pendingReference,
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                            fontSize: 16,
                            color: AppColors.ink(context),
                          ),
                        ),
                        Text(
                          'Scan KHQR or transfer to merchant account',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted(context),
                          ),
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
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: widget.method.primaryColor.withValues(alpha: 0.1),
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
                      alignment: Alignment.center,
                      child: const Text(
                        'KHQR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.2,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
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
                            Formatters.currency(widget.amountUsd),
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 26,
                              color: widget.method.primaryColor,
                            ),
                          ),
                          Text(
                            '≈ $khrAmount ៛',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: 172,
                            height: 172,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: const Size.square(172),
                                  painter: _KhqrMatrixPainter(
                                    payload: payload,
                                    foreground: AppColors.textPrimary,
                                  ),
                                ),
                                Container(
                                  width: 38,
                                  height: 38,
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
              const SizedBox(height: 14),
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
              const SizedBox(height: 14),
              TextField(
                controller: _refController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Transfer Reference / Receipt No.',
                  hintText: 'Enter ABA or ACLEDA transaction ID',
                  prefixIcon: Icon(Icons.receipt_outlined),
                ),
              ),
              const SizedBox(height: 18),
              GradientButton(
                label: 'I Have Completed Payment',
                icon: Icons.verified_outlined,
                onPressed: () {
                  final ref = _refController.text.trim().isEmpty
                      ? widget.pendingReference
                      : _refController.text.trim();
                  Navigator.of(context).pop(BankPaymentResult(reference: ref));
                },
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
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

/// Renders a crisp 21x21 QR-style matrix with standard corner finder patterns.
class _KhqrMatrixPainter extends CustomPainter {
  final String payload;
  final Color foreground;

  const _KhqrMatrixPainter({
    required this.payload,
    required this.foreground,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const grid = 21;
    final cell = size.width / grid;
    final paint = Paint()..color = foreground;
    final clear = Paint()..color = Colors.white;

    canvas.drawRect(Offset.zero & size, clear);

    bool inFinder(int r, int c) {
      final tl = r < 8 && c < 8;
      final tr = r < 8 && c >= grid - 8;
      final bl = r >= grid - 8 && c < 8;
      return tl || tr || bl;
    }

    void drawFinder(int top, int left) {
      canvas.drawRect(
        Rect.fromLTWH(left * cell, top * cell, 7 * cell, 7 * cell),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH((left + 1) * cell, (top + 1) * cell, 5 * cell, 5 * cell),
        clear,
      );
      canvas.drawRect(
        Rect.fromLTWH((left + 2) * cell, (top + 2) * cell, 3 * cell, 3 * cell),
        paint,
      );
    }

    drawFinder(0, 0);
    drawFinder(0, grid - 7);
    drawFinder(grid - 7, 0);

    var seed = 0x811C9DC5;
    for (final code in payload.codeUnits) {
      seed ^= code;
      seed = (seed * 0x01000193) & 0xFFFFFFFF;
    }

    for (var r = 0; r < grid; r++) {
      for (var c = 0; c < grid; c++) {
        if (inFinder(r, c)) continue;
        // Skip center logo cutout.
        if (r >= 8 && r <= 12 && c >= 8 && c <= 12) continue;

        final bitMix = ((seed ^ (r * 37 + c * 17)) * 2654435761) & 0xFFFFFFFF;
        final isTiming = (r == 6 || c == 6) && ((r + c).isEven);
        if (isTiming || (bitMix & 1) == 0) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell, r * cell, cell * 0.94, cell * 0.94),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KhqrMatrixPainter oldDelegate) =>
      oldDelegate.payload != payload || oldDelegate.foreground != foreground;
}

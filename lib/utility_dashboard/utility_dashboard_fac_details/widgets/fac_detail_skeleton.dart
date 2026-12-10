import 'package:flutter/material.dart';

import '../../utility_dashboard_overview/main_layout/ucs_tokens.dart';
import '../../utility_dashboard_overview/main_layout/ucs_widgets.dart';

/// Man hinh cho khi mo Fac detail: khung xuong dung bo cuc that (map + bang
/// dong dien | bao cao) + the tien do o giua. An di khi du data -> khong con
/// canh "nhap nhay" tung phan.
class FacDetailSkeleton extends StatelessWidget {
  final String facId;
  final bool liveDone;
  final bool currentsDone;
  final bool reportDone;

  const FacDetailSkeleton({
    super.key,
    required this.facId,
    required this.liveDone,
    required this.currentsDone,
    required this.reportDone,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        UcsShimmer(
          child: LayoutBuilder(
            builder: (context, c) {
              final mapW = (c.maxWidth - Ucs.gap) * .5;
              final tableH = (c.maxHeight * .4).clamp(140.0, 420.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: mapW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Expanded(child: _MapBlock()),
                        const SizedBox(height: Ucs.gap),
                        SizedBox(height: tableH, child: const _TableBlock()),
                      ],
                    ),
                  ),
                  const SizedBox(width: Ucs.gap),
                  const Expanded(child: _ReportBlock()),
                ],
              );
            },
          ),
        ),
        Center(
          child: _ProgressCard(
            facId: facId,
            steps: [
              ('Layout & live signals', liveDone),
              ('Panel current', currentsDone),
              ('Consumption report', reportDone),
            ],
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── khung xuong ─────────────────────────

const _fill = UcsSkeleton(height: double.infinity, radius: Ucs.radiusCard);

class _Outline extends StatelessWidget {
  final Widget child;

  const _Outline({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Ucs.radiusCard),
        border: Border.all(color: Ucs.border),
      ),
      padding: const EdgeInsets.all(14),
      child: child,
    );
  }
}

class _MapBlock extends StatelessWidget {
  const _MapBlock();

  @override
  Widget build(BuildContext context) {
    return const _Outline(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UcsSkeleton(width: 3, height: 16, radius: 2),
              SizedBox(width: 10),
              UcsSkeleton(width: 130, height: 14),
              Spacer(),
              UcsSkeleton(width: 220, height: 10),
            ],
          ),
          SizedBox(height: 18),
          Expanded(child: _fill),
        ],
      ),
    );
  }
}

class _TableBlock extends StatelessWidget {
  const _TableBlock();

  @override
  Widget build(BuildContext context) {
    return _Outline(
      child: LayoutBuilder(
        builder: (context, c) {
          final rows = ((c.maxHeight - 52) / 26).floor().clamp(0, 14);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  UcsSkeleton(width: 3, height: 16, radius: 2),
                  SizedBox(width: 10),
                  UcsSkeleton(width: 120, height: 14),
                  Spacer(),
                  UcsSkeleton(width: 130, height: 22, radius: 8),
                ],
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < rows; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      const UcsSkeleton(width: 90, height: 12),
                      const SizedBox(width: 24),
                      for (var k = 0; k < 4; k++) ...[
                        const Expanded(child: UcsSkeleton(height: 12)),
                        const SizedBox(width: 18),
                      ],
                      Expanded(
                        flex: 2,
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: .25 + (rows - i) / rows * .55,
                          child: const UcsSkeleton(height: 6, radius: 3),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ReportBlock extends StatelessWidget {
  const _ReportBlock();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        SizedBox(height: 52, child: _fill),
        SizedBox(height: Ucs.gap),
        SizedBox(
          height: 100,
          child: Row(
            children: [
              Expanded(child: _fill),
              SizedBox(width: Ucs.gap),
              Expanded(child: _fill),
              SizedBox(width: Ucs.gap),
              Expanded(child: _fill),
              SizedBox(width: Ucs.gap),
              Expanded(child: _fill),
            ],
          ),
        ),
        SizedBox(height: Ucs.gap),
        Expanded(
          flex: 4,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: _fill),
              SizedBox(width: Ucs.gap),
              Expanded(flex: 6, child: _fill),
            ],
          ),
        ),
        SizedBox(height: Ucs.gap),
        Expanded(flex: 5, child: _fill),
      ],
    );
  }
}

// ───────────────────────── the tien do ─────────────────────────

class _ProgressCard extends StatelessWidget {
  final String facId;
  final List<(String, bool)> steps;

  const _ProgressCard({required this.facId, required this.steps});

  @override
  Widget build(BuildContext context) {
    final done = steps.where((s) => s.$2).length;

    return Container(
      width: 300,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: Ucs.surface.withValues(alpha: .96),
        borderRadius: BorderRadius.circular(Ucs.radiusCard),
        border: Border.all(color: Ucs.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Ucs.elec,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Loading $facId', style: Ucs.t15()),
                    Text('Preparing the facility dashboard', style: Ucs.t11()),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: done / steps.length),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v.clamp(.06, 1.0),
                minHeight: 3,
                color: Ucs.elec,
                backgroundColor: Ucs.border,
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final (label, ok) in steps)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: ok
                        ? const Icon(
                            Icons.check_circle_rounded,
                            key: ValueKey(true),
                            size: 15,
                            color: Ucs.good,
                          )
                        : const SizedBox.square(
                            key: ValueKey(false),
                            dimension: 15,
                            child: Padding(
                              padding: EdgeInsets.all(2.5),
                              child: CircularProgressIndicator(
                                strokeWidth: 1.6,
                                color: Ucs.muted,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Text(label, style: Ucs.t13(color: ok ? Ucs.text : Ucs.muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

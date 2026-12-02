import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../data/models/running_timer.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../state/app_state.dart';
import '../record/record_sheet.dart';

/// 进行中的时段计时条。常驻 shell 顶部，有计时才占位。
///
/// 计时只用数据库里的 started_at 现算，进程被杀、退出重进、跨天跨夜
/// 都不会丢；多个类别可以同时计时，各自一行。
class RunningTimersBar extends StatefulWidget {
  const RunningTimersBar({super.key, this.safeTop = false});

  /// 今日页没有独立顶栏，需要自己让出状态栏。
  final bool safeTop;

  @override
  State<RunningTimersBar> createState() => _RunningTimersBarState();
}

class _RunningTimersBarState extends State<RunningTimersBar> {
  Timer? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final has = AppScope.of(context).runningTimers.isNotEmpty;
    if (has && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!has && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _elapsed(RunningTimer timer, AppState state) {
    var d = state.now.difference(timer.start);
    if (d.isNegative) d = Duration.zero;
    final h = d.inHours;
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Future<void> _end(BuildContext context, RunningTimer timer) async {
    final state = AppScope.of(context);
    var end = state.now;
    if (end.difference(timer.start).inSeconds < 60) {
      end = timer.start.add(const Duration(minutes: 1));
    }
    var left = 0;
    var right = 0;
    if (timer.side.isNotEmpty) {
      // 当前这一段还没换下来，结束时补进本侧。
      final sides = _liveSides(timer, state);
      left = sides.$1;
      right = sides.$2;
      final total = end.difference(timer.start).inSeconds;
      final missing = total - (left + right);
      if (missing > 0) {
        if (timer.side == '右') {
          right += missing;
        } else {
          left += missing;
        }
      }
    }
    final saved = await openRecordSheet(
      context,
      category: timer.category,
      initialType: timer.type,
      initialStart: timer.start,
      initialEnd: end,
      initialLeftSec: left,
      initialRightSec: right,
    );
    // 用户取消保存时计时继续跑，不会凭空丢掉一段睡眠 / 亲喂。
    if (saved == true) await state.clearTimerOf(timer.category);
  }

  /// 计时条上的实时两侧秒数（含当前这一段）。
  (int, int) _liveSides(RunningTimer timer, AppState state) {
    var left = timer.leftSec;
    var right = timer.rightSec;
    if (timer.side.isEmpty) return (left, right);
    var sec = state.now.difference(timer.segmentStart).inSeconds;
    if (sec < 0) sec = 0;
    if (timer.side == '右') {
      right += sec;
    } else {
      left += sec;
    }
    return (left, right);
  }

  Future<void> _discard(BuildContext context, RunningTimer timer) async {
    final state = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('丢弃这段计时？')),
        content: Text(tr('丢弃后不会生成记录。')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('取消')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              tr('丢弃'),
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await state.discardTimer(timer.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final state = AppScope.of(context);
    final timers = state.runningTimers;
    if (timers.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('running-timers-bar'),
      color: t.surface,
      child: SafeArea(
        top: widget.safeTop,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final timer in timers)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        size: 15,
                        color: t.accentStrong,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${timer.type.isEmpty ? _labelOf(state, timer) : displayType(timer.type, builtin: !timer.category.startsWith('custom:'))}'
                          ' · ${_elapsed(timer, state)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: YayaText.body(
                            t,
                            12,
                            color: t.accentStrong,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (timer.side.isNotEmpty)
                        TextButton(
                          key: ValueKey('timer-switch-${timer.id}'),
                          onPressed: () => state.switchTimerSide(timer.id),
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(tr('换侧')),
                        ),
                      TextButton(
                        key: ValueKey('timer-end-${timer.id}'),
                        onPressed: () => _end(context, timer),
                        style: TextButton.styleFrom(
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(tr('结束')),
                      ),
                      IconButton(
                        key: ValueKey('timer-discard-${timer.id}'),
                        onPressed: () => _discard(context, timer),
                        icon: const Icon(Icons.close, size: 15),
                        color: t.muted,
                        tooltip: tr('丢弃计时'),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 28,
                          height: 28,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _labelOf(AppState state, RunningTimer timer) {
    if (timer.category.startsWith('custom:')) {
      return state.categoryDef(timer.category)?.label ?? timer.type;
    }
    return displayCategoryLabel(timer.category);
  }
}

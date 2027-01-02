import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../l10n/formats.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../widgets/baby_avatar.dart';
import '../../widgets/yaya_logo.dart';
import '../growth/growth_page.dart';
import '../growth/growth_peek.dart';
import '../health/health_page.dart';
import '../me/me_page.dart';
import '../record/category_picker.dart';
import '../today/today_page.dart';
import '../../services/widget_bridge.dart';
import '../trend/trend_page.dart';
import 'running_timers_bar.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;

  /// 点 logo 回首页时 +1：用新 key 重建今日页，顺带回到「今天」和顶部。
  int _homeEpoch = 0;

  /// 切页时只做一次很短的整体淡入 + 轻微上移；列表本身不加逐项动画。
  late final AnimationController _pageAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  late final Animation<double> _pageCurve = CurvedAnimation(
    parent: _pageAnim,
    curve: Curves.easeOutCubic,
  );
  late final Animation<double> _pageOpacity = Tween<double>(
    begin: 0.72,
    end: 1,
  ).animate(_pageCurve);
  late final Animation<Offset> _pageSlide = Tween<Offset>(
    begin: const Offset(0, 0.012),
    end: Offset.zero,
  ).animate(_pageCurve);

  VoidCallback? _widgetHomeListener;
  WidgetBridge? _widgetBridge;

  @override
  void initState() {
    super.initState();
    // 首启说明放在首帧之后：此时 AppScope 已可用，弹窗也能正常拿主题。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeWelcome();
      final widgets = AppScope.widgetsOf(context);
      if (widgets != null) {
        void listener() {
          if (mounted) _goHome();
        }

        _widgetBridge = widgets;
        _widgetHomeListener = listener;
        widgets.homeTabSignal.addListener(listener);
      }
    });
  }

  @override
  void dispose() {
    final listener = _widgetHomeListener;
    if (listener != null && _widgetBridge != null) {
      _widgetBridge?.homeTabSignal.removeListener(listener);
    }
    _pageAnim.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_index == index) return;
    setState(() => _index = index);
    final animationsOff =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!animationsOff) _pageAnim.forward(from: 0);
  }

  /// logo 点按：任何页面都回到今日页；已在今日页时也重置回今天。
  void _goHome() {
    final wasHome = _index == 0;
    setState(() {
      _index = 0;
      _homeEpoch++;
    });
    final animationsOff =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!wasHome && !animationsOff) _pageAnim.forward(from: 0);
  }

  /// logo 长按：先看一株小芽，再随机翻一张旧照片；可继续进成长相册。
  Future<void> _openGrowthPeek() async {
    final state = AppScope.of(context);
    final photos = await state.babyPhotos();
    if (!mounted) return;
    final openAlbum = await showGrowthPeek(
      context,
      photos: photos,
      store: state.attachmentStore,
    );
    if (openAlbum == true && mounted) {
      await showGrowthAlbum(
        context,
        photos: photos,
        store: state.attachmentStore,
      );
    }
  }

  Future<void> _maybeWelcome() async {
    if (!mounted) return;
    final state = AppScope.of(context);
    if (!state.needsSamplePrompt) return;
    final loadSample = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(tr('欢迎使用芽芽记')),
        content: Text(
          tr(
            '芽芽记会把喂奶、睡眠、尿裤、成长与健康记录都留在本机，'
            '不需要账号，也不需要联网。\n\n'
            '可以先加载一份示例数据看看效果，也可以从空白档案开始。'
            '示例记录带独立标记，之后随时能在「我的 → 数据 → 示例数据」'
            '导入或清除，不会影响自己记录的内容。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('从空白开始')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('加载示例数据')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (loadSample == true) {
      final count = await state.loadSampleData();
      if (!mounted) return;
      showPhaseToast(context, tr('已加载 {n} 条示例记录', {'n': count}));
    } else {
      await state.startBlankData();
      if (!mounted) return;
      showPhaseToast(context, tr('已创建宝宝档案，可在「我的」里完善信息'));
    }
  }

  static const _tabs = [
    ('今日', Icons.home_outlined),
    ('趋势', Icons.bar_chart),
    ('健康', Icons.schedule),
    ('成长', Icons.trending_up),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasTimers = AppScope.of(context).runningTimers.isNotEmpty;
    Widget pages = IndexedStack(
      index: _index,
      children: [
        TodayPage(
          // 换 key 才会真正回到「今天」并回到顶部；IndexedStack 会保留其它页状态。
          key: ValueKey('today-$_homeEpoch'),
          onOpenProfile: () => _selectTab(4),
          onLogoTap: _goHome,
          onLogoLongPress: _openGrowthPeek,
        ),
        TrendPage(active: _index == 1),
        const HealthPage(),
        const GrowthPage(),
        const MePage(),
      ],
    );
    // 今日页的计时条在它自己的顶栏之上，状态栏由计时条让出；
    // 此时顶栏不能再让一次，否则中间会空出一条状态栏高的缝。
    if (_index == 0 && hasTimers) {
      pages = MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: pages,
      );
    }
    // RepaintBoundary 让淡入只重合成一层，不重绘整棵页面树。
    pages = RepaintBoundary(
      child: FadeTransition(
        opacity: _pageOpacity,
        child: SlideTransition(position: _pageSlide, child: pages),
      ),
    );
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          // 状态栏的安全区只在这里让出来一次：外层同色容器把状态栏区域
          // 和 52 高的顶栏连成一条，内层 SafeArea 把内容推到状态栏下方。
          // 不要在 body 之外再加 SafeArea，也不要把 top 关掉，否则要么
          // 内容压到状态栏底下，要么出现两条叠起来的色带。
          // 今日页把宝宝/日期合并成一条自有顶栏，这里不再重复一条。
          if (_index != 0)
            Container(
              color: t.surface,
              child: SafeArea(
                bottom: false,
                child: _TopBar(
                  onBabyTap: () => _selectTab(4),
                  onLogoTap: _goHome,
                  onLogoLongPress: _openGrowthPeek,
                ),
              ),
            ),
          // 计时条常驻在内容之上：今日页自带顶栏，需要自己让出状态栏；
          // 其它页放在顶栏下方。
          RunningTimersBar(safeTop: _index == 0),
          Expanded(child: pages),
        ],
      ),
      bottomNavigationBar: _tabBar(context),
      floatingActionButton: _addButton(context),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }

  Widget _tabBar(BuildContext context) {
    final t = context.tokens;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      height: 58 + safeBottom,
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.border.withValues(alpha: 0.5))),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(
                left: 4,
                right: 4,
                top: 6,
                bottom: safeBottom,
              ),
              child: Row(
                children: [
                  Expanded(child: _tabButton(0)),
                  Expanded(child: _tabButton(1)),
                  const SizedBox(width: 72),
                  Expanded(child: _tabButton(2)),
                  Expanded(child: _tabButton(3)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabButton(int index) {
    final t = context.tokens;
    final selected = _index == index;
    final label = tr(_tabs[index].$1);
    final icon = _tabs[index].$2;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _selectTab(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 44),
          decoration: BoxDecoration(
            color: selected ? t.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: selected ? t.accentStrong : t.muted),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                style: YayaText.body(
                  t,
                  10.5,
                  color: selected ? t.accentStrong : t.muted,
                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addButton(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: tr('新建记录'),
      child: InkResponse(
        radius: 34,
        onTap: () => openCategoryPicker(context),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: t.accentStrong,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: t.surface, spreadRadius: 5),
              BoxShadow(
                color: t.accent.withValues(alpha: 0.55),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Icon(Icons.add, size: 26, color: t.onAccent),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onBabyTap,
    required this.onLogoTap,
    required this.onLogoLongPress,
  });

  final VoidCallback onBabyTap;
  final VoidCallback onLogoTap;
  final VoidCallback onLogoLongPress;

  /// 单行固定高度（不含系统状态栏）：左边宝宝信息、中间 logo、右边龄期。
  static const double barHeight = 52;
  static const double iconSize = 24;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.tokens;
    final baby = state.baby;
    return Container(
      height: barHeight,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(
          bottom: BorderSide(color: t.border.withValues(alpha: 0.5)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('topbar-profile'),
                borderRadius: BorderRadius.circular(10),
                onTap: onBabyTap,
                child: Row(
                  children: [
                    BabyAvatar(baby: baby, size: iconSize),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        baby?.name ?? tr('未建档案'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: YayaText.display(t, 15, height: 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 44,
            child: Center(
              child: YayaLogo(
                key: const ValueKey('topbar-logo'),
                size: 26,
                onTap: onLogoTap,
                onLongPress: onLogoLongPress,
              ),
            ),
          ),
          // 右侧也用 Expanded 与左侧等宽，中间 logo 才会精确居中，
          // 不再因为「名字 + 龄期」宽度不同把 logo 挤到一侧。
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                baby == null
                    ? tr('建立档案')
                    : (baby.birth.isEmpty
                          ? tr('未填生日')
                          : fmtAgeDays(state.ageDays)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: YayaText.mono(t, 10.5, color: t.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void showPhaseToast(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(content: Text(text), duration: const Duration(milliseconds: 1800)),
  );
}

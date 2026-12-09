import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Oink 风格的积木：平面卡片 + 发丝线 + 墨色主操作。
/// 所有尺寸/圆角按 4pt 栅格，圆角取 12/16/20，控件才做胶囊。

class OkTopBar extends StatelessWidget {
  const OkTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: <Widget>[
          if (onBack != null) ...<Widget>[
            _RoundIcon(icon: Icons.arrow_back_ios_new_rounded, onTap: onBack),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                    color: c.text2,
                  ),
                ),
                ?_subtitleLine(subtitle, c),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

Widget? _subtitleLine(String? subtitle, OkColors c) {
  if (subtitle == null) return null;
  return Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text(
      subtitle,
      style: TextStyle(fontSize: 11, color: c.text2.withValues(alpha: 0.75)),
    ),
  );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.line2),
            color: c.card,
          ),
          child: Icon(icon, size: 16, color: c.text2),
        ),
      ),
    );
  }
}

/// 右上角的主题按钮：图标随当前档位变化，点击循环三档。
class OkThemeButton extends StatelessWidget {
  const OkThemeButton({super.key, required this.controller});
  final ThemeController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Tooltip(
      message: '主题：${controller.label}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            await controller.cycle();
            if (context.mounted) {
              final messenger = ScaffoldMessenger.maybeOf(context);
              messenger?.hideCurrentSnackBar();
              messenger?.showSnackBar(
                SnackBar(
                  duration: const Duration(milliseconds: 1100),
                  content: Text('主题：${controller.label}'),
                ),
              );
            }
          },
          customBorder: const CircleBorder(),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c.line2),
              color: c.card,
            ),
            child: Icon(controller.icon, size: 16, color: c.text2),
          ),
        ),
      ),
    );
  }
}

class OkTitle extends StatelessWidget {
  const OkTitle({super.key, required this.title, this.lede});

  final String title;
  final String? lede;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final compact = MediaQuery.sizeOf(context).height < 780;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            fontSize: compact ? 26 : 30,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            color: c.text,
          ),
        ),
        if (lede != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              lede!,
              style: TextStyle(fontSize: 13.5, height: 1.45, color: c.text2),
            ),
          ),
      ],
    );
  }
}

class OkCard extends StatelessWidget {
  const OkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color,
    this.radius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.line),
        boxShadow: <BoxShadow>[
          BoxShadow(color: c.hi, offset: const Offset(0, 1), blurRadius: 0),
        ],
      ),
      child: child,
    );
  }
}

class OkSectionHead extends StatelessWidget {
  const OkSectionHead({super.key, required this.title, this.count});

  final String title;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.text),
          ),
          const Spacer(),
          if (count != null)
            Text(
              count!,
              style: TextStyle(
                fontSize: 11.5,
                color: c.text2,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

enum OkChipTone { neutral, ok, warn, danger }

class OkChip extends StatelessWidget {
  const OkChip({super.key, required this.label, this.tone = OkChipTone.neutral, this.dot = false});

  final String label;
  final OkChipTone tone;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final (Color fg, Color bg) = switch (tone) {
      OkChipTone.ok => (c.okText, c.okSoft),
      OkChipTone.warn => (c.accentText, c.accentSoft),
      OkChipTone.danger => (c.badText, c.badSoft),
      OkChipTone.neutral => (c.text2, c.fill),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dot) ...<Widget>[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: switch (tone) {
                  OkChipTone.ok => c.ok,
                  OkChipTone.warn => c.accent,
                  OkChipTone.danger => c.bad,
                  OkChipTone.neutral => c.text2,
                },
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: fg),
          ),
        ],
      ),
    );
  }
}

/// 卡内的一行键值：左侧说明、右侧数值（数字用等宽 + tabular）。
class OkKeyValue extends StatelessWidget {
  const OkKeyValue({super.key, required this.pairs});

  final List<(String, String)> pairs;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return OkCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < pairs.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : Border(top: BorderSide(color: c.line)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(pairs[i].$1, style: TextStyle(fontSize: 12, color: c.text2)),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      pairs[i].$2,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                        fontFamily: 'monospace',
                        fontFamilyFallback: kMonoFallback,
                        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class OkButton extends StatelessWidget {
  const OkButton.primary({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = 48,
    this.busy = false,
  })  : _kind = _Kind.primary,
        accent = false;

  const OkButton.accent({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = 48,
    this.busy = false,
  })  : _kind = _Kind.primary,
        accent = true;

  const OkButton.outline({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = 44,
    this.busy = false,
  })  : _kind = _Kind.outline,
        accent = false;

  final _Kind _kind;
  final bool accent;
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  final bool busy;

  bool get _enabled => onTap != null && !busy;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final isPrimary = _kind == _Kind.primary;
    final bg = isPrimary ? (accent ? c.accent : c.ink) : c.card;
    final fg = isPrimary ? (accent ? const Color(0xFF1B1C22) : c.onInk) : c.text;

    return Opacity(
      opacity: _enabled ? 1 : 0.42,
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _enabled ? onTap : null,
          child: Container(
            height: height,
            alignment: Alignment.center,
            decoration: isPrimary
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(height / 2),
                    border: Border.all(color: c.line),
                  )
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(height / 2),
                    border: Border.all(color: c.line2),
                  ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (busy)
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 1.8, color: fg),
                  )
                else if (icon != null)
                  Icon(icon, size: 17, color: fg),
                if (busy || icon != null) const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: isPrimary ? 15 : 14,
                    fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _Kind { primary, outline }

/// 运行日志：well 底、等宽正文、底部渐隐；anchorBottom 时贴底显示最新几行。
class OkLogPanel extends StatefulWidget {
  const OkLogPanel({
    super.key,
    required this.lines,
    this.maxHeight = 300,
    this.anchorBottom = false,
    this.onCopy,
    this.label = '运行日志',
    this.fill = false,
  });

  final List<(String, String, String)> lines; // (phase, time, message)
  final double maxHeight;
  final bool anchorBottom;
  final VoidCallback? onCopy;
  final String label;
  final bool fill;

  @override
  State<OkLogPanel> createState() => _OkLogPanelState();
}

class _OkLogPanelState extends State<OkLogPanel> {
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(covariant OkLogPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.anchorBottom && widget.lines.length != oldWidget.lines.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final lines = widget.lines;
    final box = Container(
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Stack(
        children: <Widget>[
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxHeight),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (Rect rect) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.white.withValues(alpha: widget.anchorBottom ? 0.0 : 1.0),
                  Colors.white,
                  Colors.white,
                  Colors.white.withValues(alpha: 0.0),
                ],
                stops: const <double>[0.0, 0.16, 0.86, 1.0],
              ).createShader(rect),
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 10, 34, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (int i = 0; i < lines.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SizedBox(
                              width: 60,
                              child: Text(
                                lines[i].$2,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.55,
                                  color: c.text2,
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: kMonoFallback,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 62,
                              child: Text(
                                lines[i].$1,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.55,
                                  color: c.accentText,
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: kMonoFallback,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                lines[i].$3,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.55,
                                  color: i == lines.length - 1 ? c.text : c.text2,
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: kMonoFallback,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.onCopy != null)
            Positioned(
              right: 6,
              top: 6,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onCopy,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(Icons.copy_rounded, size: 13, color: c.text2),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: widget.fill ? MainAxisSize.max : MainAxisSize.min,
      children: <Widget>[
        OkSectionHead(title: widget.label, count: '${lines.length} 条'),
        if (widget.fill) Flexible(child: box) else box,
      ],
    );
  }
}

/// 应用标识：圆角方形图标 + 名称 + 包名 + 可选右侧 chip。
class OkAppTile extends StatelessWidget {
  const OkAppTile({
    super.key,
    required this.name,
    required this.packageName,
    this.iconBytes,
    this.chip,
  });

  final String name;
  final String packageName;
  final Uint8List? iconBytes;
  final Widget? chip;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final compact = MediaQuery.sizeOf(context).height < 780;
    final side = compact ? 42.0 : 46.0;
    return OkCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: <Widget>[
          Container(
            width: side,
            height: side,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.line),
            ),
            child: iconBytes == null
                ? Center(
                    child: Icon(
                      Icons.android_rounded,
                      size: 22,
                      color: c.accentText,
                    ),
                  )
                : Image.memory(iconBytes!, fit: BoxFit.cover, gaplessPlayback: true),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  packageName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: c.text2,
                    fontFamily: 'monospace',
                    fontFamilyFallback: kMonoFallback,
                  ),
                ),
              ],
            ),
          ),
          if (chip != null) ...<Widget>[const SizedBox(width: 8), chip!],
        ],
      ),
    );
  }
}

/// 进度：大字百分比 + 细轨道 + 当前文件 + 已写/总量 + 预计剩余。
class OkProgress extends StatelessWidget {
  const OkProgress({
    super.key,
    required this.percent,
    required this.label,
    this.detail,
    this.eta,
  });

  final double percent; // 0..1
  final String label;
  final String? detail;
  final String? eta;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final pct = (percent.clamp(0.0, 1.0) * 100).floor();
    return OkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: '$pct',
                  style: TextStyle(
                    fontSize: 38,
                    height: 1.0,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                    fontFamily: 'monospace',
                    fontFamilyFallback: kMonoFallback,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: '%',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: c.text2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Container(
              height: 6,
              color: c.well,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: percent.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: c.text,
              fontFamily: 'monospace',
              fontFamilyFallback: kMonoFallback,
            ),
          ),
          if (detail != null || eta != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: <Widget>[
                  if (detail != null)
                    Text(
                      detail!,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: c.text2,
                        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                  const Spacer(),
                  if (eta != null)
                    Text(eta!, style: TextStyle(fontSize: 11.5, color: c.text2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 提示卡：失败用 bad 软底、成功用 ok 软底，左上角是等宽码。
class OkNotice extends StatelessWidget {
  const OkNotice({
    super.key,
    required this.code,
    required this.title,
    this.body,
    this.tone = OkChipTone.danger,
  });

  final String code;
  final String title;
  final String? body;
  final OkChipTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final (Color bg, Color fg) = switch (tone) {
      OkChipTone.ok => (c.okSoft, c.okText),
      OkChipTone.warn => (c.accentSoft, c.accentText),
      OkChipTone.danger => (c.badSoft, c.badText),
      OkChipTone.neutral => (c.fill, c.text2),
    };
    return OkCard(
      color: bg,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            code,
            style: TextStyle(
              fontSize: 11.5,
              letterSpacing: 0.2,
              color: fg,
              fontFamily: 'monospace',
              fontFamilyFallback: kMonoFallback,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.text),
          ),
          if (body != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                body!,
                style: TextStyle(fontSize: 12.5, height: 1.5, color: c.text2),
              ),
            ),
        ],
      ),
    );
  }
}

/// 屏幕骨架：标题区 + 可滚动正文 + 固定在拇指区的操作。
class OkScreen extends StatelessWidget {
  const OkScreen(
    this.sections, {
    super.key,
    this.actions,
    this.footnote,
    this.scrollable = true,
    this.pinActions = true,
  });

  final List<Widget> sections;
  final List<Widget>? actions;
  final String? footnote;
  final bool scrollable;
  final bool pinActions;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final compact = MediaQuery.sizeOf(context).height < 780;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < sections.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == sections.length - 1 ? 0 : 14),
            child: sections[i],
          ),
      ],
    );

    final actionsBlock = actions == null
        ? null
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < actions!.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                  child: actions![i],
                ),
              if (footnote != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    footnote!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, height: 1.4, color: c.text2),
                  ),
                ),
            ],
          );

    Widget scrollArea(Widget child) => scrollable
        ? SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: child,
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: child,
          );

    if (!pinActions) {
      return Column(
        children: <Widget>[
          Expanded(
            child: scrollArea(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  body,
                  if (actionsBlock != null) ...<Widget>[
                    const SizedBox(height: 20),
                    actionsBlock,
                    SizedBox(height: compact ? 8 : 16),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: <Widget>[
        Expanded(child: scrollArea(body)),
        if (actionsBlock != null)
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, compact ? 8 : 12),
            child: actionsBlock,
          ),
      ],
    );
  }
}

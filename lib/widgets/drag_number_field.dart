import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../theme/app_experience.dart';
import '../theme/app_constants.dart';
import '../theme/design_tokens.dart';
import 'number_keypad.dart';

/// 数字框：单击弹出本软件自带的小键盘编辑，长按约 0.7s 后上下滑动调节。
///
/// - 编辑时数字全部选中、可直接输入新值，右侧临时显示红圈叉号可清空；
/// - 键盘宽度约为屏幕 1/2、高度约 1/3，位置动态调整，避免遮挡当前卡片
///   及其左右相邻卡片；
/// - 长按拖动：前 24px 为安全区，超过后非线性加速，数值跳动带震动。
/// - [enableDrag] 为 false 时仅保留单击小键盘输入，不注册长按拖动。
class DragNumberField extends StatefulWidget {
  final String label;
  final Widget? labelSuffix;
  final double value;
  final double min;
  final double max;
  final String unit;
  final double step;

  /// 返回是否接受该数值；返回 false 时数值保持不变并给出拒绝反馈。
  final bool Function(double value) onChanged;

  /// 被拒绝时的回调（[fromDrag] 表示来自长按拖动）。
  final void Function(bool fromDrag)? onRejected;
  final bool enabled;
  final bool enableDrag;

  /// 紧凑模式：缩小内边距与字号，用于 3~4 个参数并排的成品形状卡片。
  final bool compact;

  /// 数值显示的小数位（0 或 1），与显示精度档位一致。
  final int decimals;

  /// 紧凑横排模式：标签在左、数值在右。
  final bool dense;

  /// 无边框竖排模式：标签在上、数值在下，用于卡片右侧的损耗输入。
  final bool bare;

  /// 是否高亮为当前主动参数（边框与标签用主色）。
  final bool active;
  final String Function(double)? formatValue;

  const DragNumberField({
    super.key,
    required this.label,
    this.labelSuffix,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.step,
    required this.onChanged,
    this.onRejected,
    this.enabled = true,
    this.enableDrag = true,
    this.compact = false,
    this.decimals = 0,
    this.dense = false,
    this.bare = false,
    this.active = false,
    this.formatValue,
  });

  @override
  State<DragNumberField> createState() => _DragNumberFieldState();
}

class _DragNumberFieldState extends State<DragNumberField> {
  static const double _safeZone = 24;

  /// 当前打开的编辑会话（全局唯一，避免同时弹出多个数字键盘）。
  static _DragNumberFieldState? _openEditor;

  bool _armed = false;
  double _startDy = 0;
  double _startValue = 0;
  double _lastSent = 0;

  bool _editing = false;
  late TextEditingController _editCtrl;
  OverlayEntry? _keypadEntry;

  /// 输入被拒绝时短暂标红。
  bool _rejected = false;
  Timer? _rejectTimer;

  bool get _usable =>
      widget.enabled &&
      widget.min.isFinite &&
      widget.max.isFinite &&
      widget.min <= widget.max;

  @override
  void initState() {
    super.initState();
    _editCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _removeKeypad();
    _rejectTimer?.cancel();
    if (_openEditor == this) _openEditor = null;
    _editCtrl.dispose();
    super.dispose();
  }

  /// 输入被拒绝：短促重震动 + 边框标红，并通知外层（用于提示原因）。
  void _reject({required bool fromDrag}) {
    AppExperience.of(context).heavy();
    widget.onRejected?.call(fromDrag);
    if (!mounted) return;
    setState(() => _rejected = true);
    _rejectTimer?.cancel();
    _rejectTimer = Timer(const Duration(milliseconds: 450), () {
      if (mounted) setState(() => _rejected = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final display =
        widget.formatValue?.call(widget.value) ??
        (widget.value.isFinite
            ? widget.value.toStringAsFixed(widget.decimals)
            : '--');

    return Opacity(
      opacity: _usable ? 1 : 0.45,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: (_usable && !_editing) ? _startEditing : null,
        child: RawGestureDetector(
          gestures: {
            if (widget.enableDrag)
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    () => LongPressGestureRecognizer(
                      duration: const Duration(milliseconds: 700),
                    ),
                    (recognizer) {
                      recognizer
                        ..onLongPressStart = (_usable && !_editing)
                            ? _onStart
                            : null
                        ..onLongPressMoveUpdate = (_usable && !_editing)
                            ? _onMove
                            : null
                        ..onLongPressEnd = (_) {
                          _disarm();
                        }
                        ..onLongPressCancel = _disarm;
                    },
                  ),
          },
          child: AnimatedContainer(
            duration: AppExperience.of(context).motion(
              context,
              const Duration(milliseconds: 150),
            ),
            height: widget.bare ? null : kTileHeight,
            padding: EdgeInsets.symmetric(
              horizontal: widget.bare
                  ? (widget.dense ? 0 : 2)
                  : (widget.dense ? 8 : kSpace10),
              vertical: widget.bare
                  ? (widget.dense ? 0 : 1)
                  : (widget.dense ? 4 : 5),
            ),
            decoration: widget.bare
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(kRadiusChip),
                    border: _editing || _armed || _rejected
                        ? Border.all(
                            color: _rejected ? cs.error : cs.primary,
                            width: 1.2,
                          )
                        : null,
                  )
                : appTileDecoration(
                    cs.primary,
                    active: widget.active || _editing || _armed,
                    rejected: _rejected,
                    error: cs.error,
                  ),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: widget.bare
                      ? (widget.dense
                            ? _bareRowContent(cs, display)
                            : _bareContent(cs, display))
                      : widget.dense
                      ? Row(
                          children: [
                            Flexible(
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.label.copyWith(
                                  color: AppPalette.inkSecondary,
                                ),
                              ),
                            ),
                            if (widget.labelSuffix != null) ...[
                              const SizedBox(width: 2),
                              widget.labelSuffix!,
                            ],
                            const SizedBox(width: 6),
                            Expanded(
                              child: _editing
                                  ? SizedBox(
                                      height: 22,
                                      child: TextField(
                                        controller: _editCtrl,
                                        readOnly: true,
                                        textAlign: TextAlign.right,
                                        style: AppTextStyles.value(
                                          size: 16,
                                          color: cs.primary,
                                        ),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          contentPadding: EdgeInsets.zero,
                                          border: InputBorder.none,
                                        ),
                                      ),
                                    )
                                  : Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        display,
                                        style: AppTextStyles.value(
                                          size: 16,
                                          color: _armed ? cs.primary : AppPalette.ink,
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.label.copyWith(
                                      color: widget.active || _editing || _armed
                                          ? cs.primary
                                          : AppPalette.inkSecondary,
                                    ),
                                  ),
                                ),
                                if (!widget.compact && widget.unit.isNotEmpty) ...[
                                  const SizedBox(width: 3),
                                  Text(
                                    widget.unit,
                                    style: AppTextStyles.label.copyWith(
                                      fontSize: 9,
                                      color: AppPalette.inkTertiary,
                                    ),
                                  ),
                                ],
                                if (widget.labelSuffix != null) ...[
                                  const SizedBox(width: 3),
                                  widget.labelSuffix!,
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            if (_editing)
                              SizedBox(
                                height: 26,
                                child: TextField(
                                  controller: _editCtrl,
                                  readOnly: true,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.value(
                                    size: widget.compact ? 16 : 18,
                                    color: cs.primary,
                                  ),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                    border: InputBorder.none,
                                  ),
                                ),
                              )
                            else
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  display,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.value(
                                    size: widget.compact ? 16 : 18,
                                    color: _armed ? cs.primary : AppPalette.ink,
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
    );
  }

  // ==================== Keypad editing ====================

  /// 无边框横排内容：标签左对齐、数值右对齐，用于方/圆卡片右侧的损耗。
  Widget _bareRowContent(ColorScheme cs, String display) {
    return Row(
      children: [
        Text(
          widget.label,
          maxLines: 1,
          style: AppTextStyles.label.copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppPalette.inkSecondary,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: _editing
              ? TextField(
                  controller: _editCtrl,
                  readOnly: true,
                  textAlign: TextAlign.right,
                  style: AppTextStyles.numeric(
                    size: 10.5,
                    color: cs.primary,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    display,
                    style: AppTextStyles.numeric(
                      size: 10.5,
                      color: _armed ? cs.primary : AppPalette.ink,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  /// 无边框竖排内容：小标签在上、数值在下。
  Widget _bareContent(ColorScheme cs, String display) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTextStyles.label.copyWith(
            fontSize: 9.5,
            color: AppPalette.inkSecondary,
          ),
        ),
        const SizedBox(height: 1),
        if (_editing)
          SizedBox(
            height: 16,
            child: TextField(
              controller: _editCtrl,
              readOnly: true,
              textAlign: TextAlign.center,
              style: AppTextStyles.numeric(
                size: 11,
                color: cs.primary,
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
              ),
            ),
          )
        else
          Text(
            display,
            textAlign: TextAlign.center,
            style: AppTextStyles.numeric(
              size: 11,
              color: _armed ? cs.primary : AppPalette.ink,
            ),
          ),
      ],
    );
  }

  void _startEditing() {
    if (_openEditor != null && _openEditor != this) {
      _openEditor!._cancelEdit();
    }
    _openEditor = this;

    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final overlay = Overlay.of(context);
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final screenH = media.size.height;
    final keypadW = screenW * 0.5;
    final keypadH = screenH * 0.33;
    final fieldPos = renderBox.localToGlobal(Offset.zero);
    final fieldTop = fieldPos.dy;
    final fieldBottom = fieldTop + renderBox.size.height;
    final fieldRight = fieldPos.dx + renderBox.size.width;
    final fieldCenterX = fieldPos.dx + renderBox.size.width / 2;

    // 键盘优先出现在字段下方；下方空间不足时放到上方，避免遮挡卡片。
    final double top;
    if (screenH - fieldBottom >= keypadH + 8) {
      top = fieldBottom + 8;
    } else {
      top = math.max(4, fieldTop - keypadH - 8);
    }
    final left = (fieldCenterX - keypadW / 2)
        .clamp(4.0, math.max(4, screenW - keypadW - 4))
        .toDouble();
    final xLeft = (fieldRight - 24).clamp(4.0, screenW - 24).toDouble();
    final xTop = math.max(4.0, fieldTop - 12);

    _editCtrl.text = widget.value.isFinite
        ? widget.value.toStringAsFixed(widget.decimals)
        : '';
    _editCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _editCtrl.text.length,
    );

    _keypadEntry = OverlayEntry(
      builder: (_) => Stack(
        children: [
          // 点击键盘外的页面元素即可收起键盘
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _cancelEdit,
              child: const SizedBox.expand(),
            ),
          ),
          // 红圈叉号：清空文本框（无边框的损耗输入不显示，避免遮挡相邻文字）
          if (!widget.bare)
            Positioned(
              left: xLeft,
              top: xTop,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _clearEdit,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: AppPalette.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppPalette.hairlineStrong),
                  ),
                  child: const Icon(
                    Icons.close,
                    size: 13,
                    color: AppPalette.inkSecondary,
                  ),
                ),
              ),
            ),
          Positioned(
            left: left,
            top: top,
            width: keypadW,
            height: keypadH,
            child: NumberKeypad(
              showDecimal: widget.decimals > 0,
              onDigit: _insertDigit,
              onDecimal: _insertDecimal,
              onBackspace: _deleteChar,
              onConfirm: _commitEdit,
            ),
          ),
        ],
      ),
    );
    overlay.insert(_keypadEntry!);
    setState(() => _editing = true);
  }

  void _insertDigit(String digit) {
    final text = _editCtrl.text;
    if (text == '0') {
      _editCtrl.text = digit;
      _editCtrl.selection = const TextSelection.collapsed(offset: 1);
      return;
    }
    final sel = _editCtrl.selection;
    if (sel.isValid && sel.start != sel.end) {
      final newText = text.replaceRange(sel.start, sel.end, digit);
      _editCtrl.text = newText;
      _editCtrl.selection = TextSelection.collapsed(offset: sel.start + 1);
      return;
    }
    final offset = sel.isValid ? sel.start : text.length;
    // 小数位最多 2 位。
    final dot = text.indexOf('.');
    if (dot >= 0 && offset > dot && text.length - dot - 1 >= 2) return;
    final newText = text.replaceRange(offset, offset, digit);
    _editCtrl.text = newText;
    _editCtrl.selection = TextSelection.collapsed(offset: offset + 1);
  }

  /// 小数点：已有小数点则忽略；空文本或有选区时输入 "0."。
  void _insertDecimal() {
    final text = _editCtrl.text;
    final sel = _editCtrl.selection;
    if (sel.isValid && sel.start != sel.end) {
      _editCtrl.text = '0.';
      _editCtrl.selection = const TextSelection.collapsed(offset: 2);
      return;
    }
    if (text.contains('.')) return;
    if (text.isEmpty) {
      _editCtrl.text = '0.';
      _editCtrl.selection = const TextSelection.collapsed(offset: 2);
      return;
    }
    final offset = sel.isValid ? sel.start : text.length;
    final newText = text.replaceRange(offset, offset, '.');
    _editCtrl.text = newText;
    _editCtrl.selection = TextSelection.collapsed(offset: offset + 1);
  }

  void _clearEdit() {
    AppExperience.of(context).select();
    _editCtrl.text = '';
    _editCtrl.selection = const TextSelection.collapsed(offset: 0);
  }

  /// 退格：有选区时删除选区，否则删除光标前一个字符。
  void _deleteChar() {
    final text = _editCtrl.text;
    if (text.isEmpty) return;
    final sel = _editCtrl.selection;
    if (sel.isValid && sel.start != sel.end) {
      final start = sel.start;
      _editCtrl.text = text.replaceRange(start, sel.end, '');
      _editCtrl.selection = TextSelection.collapsed(offset: start);
      return;
    }
    final offset = sel.isValid ? sel.start : text.length;
    if (offset <= 0) return;
    _editCtrl.text = text.replaceRange(offset - 1, offset, '');
    _editCtrl.selection = TextSelection.collapsed(offset: offset - 1);
  }

  void _commitEdit() {
    var text = _editCtrl.text;
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
    final input = double.tryParse(text);
    _closeEditing();
    if (input == null || input.isNaN || input.isInfinite) return;
    final clamped = input.clamp(widget.min, widget.max);
    if ((clamped - widget.value).abs() < 1e-9) return;
    if (!widget.onChanged(clamped)) _reject(fromDrag: false);
  }

  void _cancelEdit() {
    _closeEditing();
  }

  void _closeEditing() {
    _removeKeypad();
    if (_openEditor == this) _openEditor = null;
    if (mounted) setState(() => _editing = false);
  }

  void _removeKeypad() {
    _keypadEntry?.remove();
    _keypadEntry = null;
  }

  // ==================== Long-press drag ====================

  void _onStart(LongPressStartDetails details) {
    AppExperience.of(context).medium();
    setState(() {
      _armed = true;
      _startDy = details.globalPosition.dy;
      _startValue = widget.value;
      _lastSent = widget.value;
    });
  }

  void _onMove(LongPressMoveUpdateDetails details) {
    if (!_armed) return;
    final dy = details.globalPosition.dy - _startDy;
    final abs = dy.abs();
    if (abs <= _safeZone) return;

    // 非线性：d = 有效滑动距离，速度随距离增大而加快。
    final eff = abs - _safeZone;
    final raw = (eff / 16) * (1 + eff / 400);
    final ticks = raw.round();
    final delta = (dy < 0 ? 1 : -1) * ticks; // 上滑增大、下滑减小
    final target = (_startValue + delta * widget.step).clamp(
      widget.min,
      widget.max,
    );

    if ((target - _lastSent).abs() >= widget.step - 1e-9) {
      if (widget.onChanged(target)) {
        _lastSent = target;
        AppExperience.of(context).select();
      } else {
        // 拖动到无法配平的边界：重震动 + 标红并结束本次拖动。
        _reject(fromDrag: true);
        _disarm();
      }
    }
  }

  void _disarm() {
    if (!_armed) return;
    setState(() => _armed = false);
  }
}

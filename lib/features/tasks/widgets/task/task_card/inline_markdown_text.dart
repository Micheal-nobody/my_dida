import 'package:flutter/material.dart';
import 'package:markdown/markdown.dart' as md;

/// 将 Markdown 的行内语法渲染为单个 [TextSpan] 树。
///
/// 用于任务卡片这类只能展示一行的场景：块级标记会被折叠或去除，
/// 加粗、斜体、行内代码、删除线和链接仍按 Markdown 语义渲染。
class InlineMarkdownText extends StatelessWidget {
  const InlineMarkdownText(
    this.data, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow = TextOverflow.ellipsis,
  });

  final String data;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  static final md.Document _document = md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
  );

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: style,
        children: _buildSpans(
          context,
          _document.parseInline(_normalize(data)),
          null,
        ),
      ),
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  List<InlineSpan> _buildSpans(
    BuildContext context,
    List<md.Node> nodes,
    TextStyle? inheritedStyle,
  ) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      if (node is md.Text) {
        spans.add(TextSpan(text: node.textContent, style: inheritedStyle));
        continue;
      }
      if (node is! md.Element) continue;

      if (node.tag == 'br') {
        spans.add(const TextSpan(text: ' '));
        continue;
      }
      if (node.tag == 'img') {
        final alt = node.attributes['alt'];
        if (alt != null && alt.isNotEmpty) {
          spans.add(TextSpan(text: alt, style: inheritedStyle));
        }
        continue;
      }

      final tagStyle = _tagStyle(context, node.tag);
      final childStyle = tagStyle == null
          ? inheritedStyle
          : (inheritedStyle ?? const TextStyle()).merge(tagStyle);
      spans.add(
        TextSpan(
          children: _buildSpans(
            context,
            node.children ?? const <md.Node>[],
            childStyle,
          ),
        ),
      );
    }
    return spans;
  }

  TextStyle? _tagStyle(BuildContext context, String tag) {
    switch (tag) {
      case 'strong':
        return const TextStyle(fontWeight: FontWeight.w700);
      case 'em':
        return const TextStyle(fontStyle: FontStyle.italic);
      case 'del':
        return const TextStyle(decoration: TextDecoration.lineThrough);
      case 'code':
        return const TextStyle(fontFamily: 'monospace');
      case 'a':
        return TextStyle(
          color: Theme.of(context).colorScheme.primary,
          decoration: TextDecoration.underline,
        );
      default:
        return null;
    }
  }

  /// 把多行 Markdown 归一化为单行，并去掉不适合在卡片中展示的块级标记。
  static String _normalize(String input) {
    final lines = <String>[];
    for (final rawLine in input.split('\n')) {
      var line = rawLine.trim();
      if (line.startsWith('```') || line.startsWith('~~~')) continue;
      line = line
          .replaceFirst(RegExp(r'^#{1,6}\s+'), '')
          .replaceFirst(RegExp(r'^>\s?'), '')
          .replaceFirst(RegExp(r'^[-*+]\s+'), '')
          .replaceFirst(RegExp(r'^\d+\.\s+'), '');
      if (line.isNotEmpty) lines.add(line);
    }
    return lines.join(' ');
  }
}

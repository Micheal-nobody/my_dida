import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_dida/features/tasks/widgets/task/task_card/inline_markdown_text.dart';

void main() {
  Future<void> pump(WidgetTester tester, String data) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: InlineMarkdownText(data, maxLines: 1))),
    );
  }

  TextSpan rootSpan(WidgetTester tester) {
    final text = tester.widget<Text>(find.byType(Text));
    return text.textSpan! as TextSpan;
  }

  List<TextSpan> flatten(TextSpan span) {
    final spans = <TextSpan>[];
    void visit(InlineSpan current) {
      if (current is TextSpan) {
        if (current.text != null) spans.add(current);
        for (final child in current.children ?? const <InlineSpan>[]) {
          visit(child);
        }
      }
    }

    visit(span);
    return spans;
  }

  testWidgets('渲染加粗、斜体、代码、删除线与链接样式', (tester) async {
    await pump(tester, '**粗体** *斜体* `code` ~~删除~~ [链接](https://example.com)');

    final spans = flatten(rootSpan(tester));
    TextSpan spanOf(String text) =>
        spans.firstWhere((span) => span.text == text);

    expect(spanOf('粗体').style?.fontWeight, FontWeight.w700);
    expect(spanOf('斜体').style?.fontStyle, FontStyle.italic);
    expect(spanOf('code').style?.fontFamily, 'monospace');
    expect(spanOf('删除').style?.decoration, TextDecoration.lineThrough);
    expect(spanOf('链接').style?.decoration, TextDecoration.underline);
    expect(rootSpan(tester).toPlainText(), '粗体 斜体 code 删除 链接');
  });

  testWidgets('块级标记被折叠为单行', (tester) async {
    await pump(tester, '# 标题\n- 列表项\n> 引用');

    expect(rootSpan(tester).toPlainText(), '标题 列表项 引用');
  });
}

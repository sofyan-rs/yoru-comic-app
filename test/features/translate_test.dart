import 'dart:convert';

import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/error/exceptions.dart';
import 'package:dio/dio.dart';

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:yoru/core/assets/fonts.gen.dart';
import 'package:yoru/features/settings/domain/entities/app_settings.dart';
import 'package:yoru/features/translate/data/datasources/llm_translator.dart';
import 'package:yoru/features/translate/data/datasources/google_translation.dart';
import 'package:yoru/features/translate/data/ocr/background.dart';
import 'package:yoru/features/translate/data/ocr/column_lanes.dart';
import 'package:yoru/features/translate/data/ocr/ctc_decode.dart';
import 'package:yoru/features/translate/data/ocr/db_postprocess.dart';
import 'package:yoru/features/translate/data/ocr/onnx_patch.dart';
import 'package:yoru/features/translate/data/ocr/page_slices.dart';
import 'package:yoru/features/translate/data/ocr/text_grouping.dart';
import 'package:yoru/features/translate/domain/entities/glossary.dart';
import 'package:yoru/features/translate/domain/entities/page_translation.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';
import 'package:yoru/features/translate/presentation/widgets/translated_page.dart';

/// A chat server that answers every request with [content], counting them.
class _Answer implements HttpClientAdapter {
  _Answer(this.content);

  final String content;
  var requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    return ResponseBody.fromString(
      jsonEncode({
        'choices': [
          {
            'message': {'content': content},
          },
        ],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('LlmTranslatorImpl', () {
    const config = TranslatorConfig(
      baseUrl: 'https://api.example.com/v1',
      apiKey: '',
      model: 'm',
      language: 'Indonesian',
    );
    LlmTranslatorImpl translator(_Answer answer) => LlmTranslatorImpl(
      Dio()..httpClientAdapter = answer,
      GoogleTranslation(Dio()),
    );

    test('a few texts left out twice stay empty', () async {
      final answer = _Answer('{"1":"A"}');
      final out = await translator(answer)
          .translate(['x', 'y', 'z'], config: config);
      // The first answer, then the two left out asked again: one of them.
      expect(out, ['A', 'A', '']);
      expect(answer.requests, 2);
    });

    test('most texts left out twice fail, not dropped as noise', () async {
      final answer = _Answer('{"note":"sure"}');
      await expectLater(
        translator(answer).translate(['x', 'y', 'z'], config: config),
        throwsA(isA<ServerException>()),
      );
      expect(answer.requests, 2);
    });
  });

  group('dbBoxes', () {
    /// A [w] × [h] map with [boxes] filled at [value].
    Float32List map(int w, int h, List<ui.Rect> boxes, {double value = 0.9}) {
      final m = Float32List(w * h);
      for (final b in boxes) {
        for (var y = b.top.toInt(); y < b.bottom; y++) {
          for (var x = b.left.toInt(); x < b.right; x++) {
            m[y * w + x] = value;
          }
        }
      }
      return m;
    }

    test('finds separate regions and grows them', () {
      final boxes = dbBoxes(
        map(100, 100, const [
          ui.Rect.fromLTWH(10, 10, 40, 8),
          ui.Rect.fromLTWH(10, 40, 30, 8),
        ]),
        100,
        100,
      );
      expect(boxes, hasLength(2));
      final first = boxes.firstWhere((b) => b.top < 20);
      expect(first.left, lessThan(10));
      expect(first.width, greaterThan(40));
      expect(first.height, greaterThan(8));
    });

    test('drops faint regions and specks', () {
      expect(
        dbBoxes(
          map(50, 50, const [ui.Rect.fromLTWH(5, 5, 20, 10)], value: 0.4),
          50,
          50,
        ),
        isEmpty,
      );
      expect(
        dbBoxes(map(50, 50, const [ui.Rect.fromLTWH(5, 5, 1, 1)]), 50, 50),
        isEmpty,
      );
    });
  });

  test('ctcDecode merges repeats and drops blanks', () {
    // Classes: blank, 'a', 'b', space. Two lines of three steps each.
    const dictionary = ['a', 'b'];
    const best = [1, 1, 0, /* next line */ 1, 3, 2];
    const scores = [0.8, 0.8, 0.9, 0.7, 0.7, 0.7];
    final first = ctcDecode(
      best,
      scores,
      offset: 0,
      steps: 3,
      dictionary: dictionary,
    );
    expect(first.text, 'a');
    final second = ctcDecode(
      best,
      scores,
      offset: 3,
      steps: 3,
      dictionary: dictionary,
    );
    expect(second.text, 'a b');
    expect(second.score, closeTo(0.7, 1e-9));
  });

  test('withBestClass adds the two outputs and keeps the model', () {
    // ModelProto: ir_version 10, opset 14, graph with one output 'out'.
    List<int> field(int n, List<int> b) => [n << 3 | 2, b.length, ...b];
    List<int> varint(int n, int v) => [n << 3, v];
    final model = Uint8List.fromList([
      ...varint(1, 10),
      ...field(8, [...field(1, []), ...varint(2, 14)]),
      ...field(7, [
        ...field(2, 'g'.codeUnits),
        ...field(12, field(1, 'out'.codeUnits)),
      ]),
    ]);
    final patched = withBestClass(model);
    expect(onnxOutputs(patched), ['out', bestClassOutput, bestScoreOutput]);
    expect(patched.sublist(0, 2), model.sublist(0, 2));
  });

  group('groupLines', () {
    test('lines of one balloon are one block, top to bottom', () {
      final blocks = groupLines(const [
        OcrLine(rect: ui.Rect.fromLTWH(100, 130, 120, 20), text: 'SECOND'),
        OcrLine(rect: ui.Rect.fromLTWH(95, 105, 130, 20), text: 'FIRST'),
        OcrLine(rect: ui.Rect.fromLTWH(500, 100, 100, 20), text: 'OTHER'),
      ]);
      expect(blocks.map((b) => b.text), ['FIRST SECOND', 'OTHER']);
      expect(blocks.first.rect.top, 105);
      expect(blocks.first.rect.bottom, 150);
    });

    test('vertical columns join right to left, without spaces', () {
      final blocks = groupLines(const [
        OcrLine(rect: ui.Rect.fromLTWH(100, 100, 20, 90), text: 'いう'),
        OcrLine(rect: ui.Rect.fromLTWH(125, 100, 20, 100), text: 'そう'),
      ]);
      expect(blocks.single.text, 'そういう');
    });

    test('ruby beside the columns is dropped, a caption kept apart', () {
      final blocks = groupLines(const [
        OcrLine(rect: ui.Rect.fromLTWH(200, 100, 40, 150), text: 'お前は'),
        OcrLine(rect: ui.Rect.fromLTWH(155, 100, 40, 150), text: '素晴らしい'),
        OcrLine(rect: ui.Rect.fromLTWH(242, 110, 12, 30), text: 'まえ'),
        OcrLine(rect: ui.Rect.fromLTWH(242, 150, 11, 11), text: 'す'),
        // A caption in bigger lettering right beside the balloon.
        OcrLine(rect: ui.Rect.fromLTWH(90, 100, 64, 200), text: 'この笑顔'),
      ]);
      expect(blocks.map((b) => b.text), ['お前は素晴らしい', 'この笑顔']);
    });

    test('lines in one balloon are one block, however far apart', () {
      // Too far apart (and sized too differently) to join by layout alone.
      const lines = [
        OcrLine(rect: ui.Rect.fromLTWH(100, 100, 120, 20), text: 'WAIT'),
        OcrLine(rect: ui.Rect.fromLTWH(100, 160, 120, 44), text: 'FOR ME!'),
      ];
      expect(groupLines(lines).length, 2);
      final blocks = groupLines(
        lines,
        regions: const [
          OcrRegion(
            rect: ui.Rect.fromLTWH(80, 80, 160, 140),
            kind: OcrRegionKind.bubble,
          ),
        ],
      );
      expect(blocks.single.text, 'WAIT FOR ME!');
    });

    test('lines of two balloons side by side stay apart', () {
      // Close enough to join by layout alone.
      const lines = [
        OcrLine(rect: ui.Rect.fromLTWH(100, 100, 120, 20), text: 'HI'),
        OcrLine(rect: ui.Rect.fromLTWH(100, 124, 120, 20), text: 'THERE'),
      ];
      expect(groupLines(lines).single.text, 'HI THERE');
      final blocks = groupLines(
        lines,
        regions: const [
          OcrRegion(
            rect: ui.Rect.fromLTWH(90, 95, 140, 28),
            kind: OcrRegionKind.bubble,
          ),
          OcrRegion(
            rect: ui.Rect.fromLTWH(90, 122, 140, 28),
            kind: OcrRegionKind.bubble,
          ),
        ],
      );
      expect(blocks.map((b) => b.text), ['HI', 'THERE']);
    });

    test('a line the balloon missed joins the balloon it reads on from', () {
      final blocks = groupLines(
        const [
          OcrLine(rect: ui.Rect.fromLTWH(100, 100, 120, 20), text: 'ONE'),
          OcrLine(rect: ui.Rect.fromLTWH(100, 124, 120, 20), text: 'TWO'),
          OcrLine(rect: ui.Rect.fromLTWH(600, 100, 80, 20), text: 'APART'),
        ],
        regions: const [
          // Cut short: holds the first line only.
          OcrRegion(
            rect: ui.Rect.fromLTWH(90, 90, 140, 32),
            kind: OcrRegionKind.bubble,
          ),
        ],
      );
      expect(blocks.map((b) => b.text), ['ONE TWO', 'APART']);
    });

    test('pieces of one line in a balloon read left to right', () {
      final blocks = groupLines(
        const [
          OcrLine(rect: ui.Rect.fromLTWH(160, 98, 60, 20), text: 'yeah.'),
          OcrLine(rect: ui.Rect.fromLTWH(100, 100, 40, 20), text: 'Um'),
          OcrLine(rect: ui.Rect.fromLTWH(100, 124, 120, 20), text: 'I did,'),
        ],
        regions: const [
          OcrRegion(
            rect: ui.Rect.fromLTWH(90, 90, 140, 60),
            kind: OcrRegionKind.bubble,
          ),
        ],
      );
      expect(blocks.single.text, 'Um yeah. I did,');
    });

    test('a block keeps the balloon it is in, not a block of lettering', () {
      const balloon = ui.Rect.fromLTWH(80, 80, 200, 100);
      final blocks = groupLines(
        const [
          OcrLine(rect: ui.Rect.fromLTWH(100, 100, 120, 20), text: 'IN'),
          OcrLine(rect: ui.Rect.fromLTWH(500, 100, 120, 20), text: 'OUT'),
        ],
        regions: const [
          OcrRegion(rect: balloon, kind: OcrRegionKind.bubble),
          OcrRegion(
            rect: ui.Rect.fromLTWH(490, 90, 140, 40),
            kind: OcrRegionKind.freeText,
          ),
        ],
      );
      expect(blocks.map((b) => (b.text, b.balloon)), [
        ('IN', balloon),
        ('OUT', null),
      ]);
    });

    test('a nested caption goes to the smallest balloon holding it', () {
      final blocks = groupLines(
        const [
          OcrLine(rect: ui.Rect.fromLTWH(100, 100, 100, 20), text: 'OUTER'),
          OcrLine(rect: ui.Rect.fromLTWH(320, 100, 100, 20), text: 'INNER'),
        ],
        regions: const [
          // A balloon box swallowing its neighbour too.
          OcrRegion(
            rect: ui.Rect.fromLTWH(80, 80, 400, 60),
            kind: OcrRegionKind.bubble,
          ),
          OcrRegion(
            rect: ui.Rect.fromLTWH(300, 85, 140, 50),
            kind: OcrRegionKind.bubble,
          ),
        ],
      );
      expect(blocks.map((b) => b.text), ['OUTER', 'INNER']);
    });

    test('a hyphenated word is joined back', () {
      final blocks = groupLines(const [
        OcrLine(rect: ui.Rect.fromLTWH(0, 0, 100, 20), text: 'WON-'),
        OcrLine(rect: ui.Rect.fromLTWH(0, 24, 100, 20), text: 'DERFUL'),
      ]);
      expect(blocks.single.text, 'WONDERFUL');
    });
  });

  group('columnCuts', () {
    /// A white box [width] wide, 100 high, with black ink at the [lanes]'
    /// x ranges (every other row, as glyph strokes are).
    Uint8List box(int width, List<(int, int)> lanes, {bool dark = false}) {
      final bg = dark ? 0 : 255;
      final luma = Uint8List(width * 100)..fillRange(0, width * 100, bg);
      for (var y = 0; y < 100; y += 2) {
        for (final (from, to) in lanes) {
          for (var x = from; x < to; x++) {
            luma[y * width + x] = 255 - bg;
          }
        }
      }
      return luma;
    }

    test('one column alone is left as it is', () {
      expect(columnCuts(box(40, [(5, 35)]), 40, 100), isNull);
    });

    test('ruby beside a column is cut off in the middle of the gap', () {
      // A column 30 wide, ruby 8 wide to its right.
      expect(columnCuts(box(56, [(4, 34), (44, 52)]), 56, 100), [(0, 39)]);
    });

    test('stackCoverage finds a column the page missed', () {
      // A balloon's lettering, three columns wide.
      const text = ui.Rect.fromLTWH(100, 100, 90, 200);
      ui.Rect column(double left) => ui.Rect.fromLTWH(left, 100, 28, 200);
      expect(
        stackCoverage([column(100), column(131), column(162)], text),
        greaterThan(0.9),
      );
      // The middle one missed.
      expect(stackCoverage([column(100), column(162)], text), lessThan(0.75));
      expect(stackCoverage(const [], text), 0);
      // Lines stack downwards.
      expect(
        stackCoverage(const [
          ui.Rect.fromLTWH(100, 100, 90, 60),
          ui.Rect.fromLTWH(100, 170, 90, 60),
        ], text),
        closeTo(0.6, 1e-9),
      );
    });

    test('a column found twice is read once', () {
      final boxes = distinctColumns(const [
        // One column, and the same column as half of a two-column box
        // after the split.
        ui.Rect.fromLTWH(100, 100, 40, 200),
        ui.Rect.fromLTWH(98, 95, 44, 210),
        // Its neighbour, overlapping it a little.
        ui.Rect.fromLTWH(60, 100, 44, 200),
        // A line across it is not a column.
        ui.Rect.fromLTWH(90, 150, 200, 30),
      ]);
      expect(boxes, hasLength(3));
      expect(boxes, isNot(contains(const ui.Rect.fromLTWH(100, 100, 40, 200))));
    });

    test('two columns joined are read apart, on dark too', () {
      final cuts = columnCuts(
        box(70, [(2, 30), (40, 68)], dark: true),
        70,
        100,
      );
      expect(cuts, [(0, 35), (35, 70)]);
    });
  });

  test('sliceStarts covers the page with overlapping slices', () {
    expect(sliceStarts(1000, 1000), [0]);
    expect(sliceStarts(1100, 1000), [0]);
    final starts = sliceStarts(5000, 1000);
    expect(starts.first, 0);
    expect(starts.last + 1000, 5000);
    for (var i = 1; i < starts.length; i++) {
      expect(starts[i] - starts[i - 1], lessThan(1000), reason: 'overlap');
    }
  });

  group('parseTranslations', () {
    test('reads them by number, whatever their order', () {
      expect(parseTranslations('{"2":"Pergi!","1":"Halo"}', 2), [
        'Halo',
        'Pergi!',
      ]);
      expect(parseTranslations('{"translations":{"1":"A","2":"B"}}', 2), [
        'A',
        'B',
      ]);
      // The input's shape copied back, glossary and all.
      expect(
        parseTranslations(
          '{"glossary":{"ミーナ":"Mina"},"texts":{"1":"A","2":"B"}}',
          2,
        ),
        ['A', 'B'],
      );
      // A text that says "texts" is not a wrapper.
      expect(parseTranslations('{"1":"A","texts":"x"}', 1), ['A']);
    });

    test('a skipped number stays empty without shifting the rest', () {
      expect(parseTranslations('{"1":"A","3":"C"}', 3), ['A', '', 'C']);
    });

    test('still reads a plain list in order', () {
      expect(parseTranslations('```json\n["A"]\n```', 2), ['A', '']);
      expect(parseTranslations('{"translations":["A","B","C"]}', 2), [
        'A',
        'B',
      ]);
    });

    test('reads the texts out of broken JSON', () {
      expect(
        parseTranslations(
          r'{"1": "Dan di situlah," "2": "kesadaranku \"pun\" memudar."}',
          2,
        ),
        ['Dan di situlah,', 'kesadaranku "pun" memudar.'],
      );
    });

    test('no JSON throws', () {
      expect(
        () => parseTranslations('Sorry, I cannot.', 1),
        throwsFormatException,
      );
    });
  });

  test('a request carries the glossary before the context and texts', () {
    final message = userMessage(
      ['ミーナ!', 'ああ'],
      context: ['Halo.'],
      glossary: const [
        GlossaryEntry(source: 'ミーナ', target: 'Mina', note: 'perempuan'),
        GlossaryEntry(source: 'アデル', target: 'Adel'),
      ],
    );
    expect(
      message,
      '{"glossary":{"ミーナ":"Mina (perempuan)","アデル":"Adel"},'
      '"before":["Halo."],"texts":{"1":"ミーナ!","2":"ああ"}}',
    );
    expect(userMessage(['A']), '{"texts":{"1":"A"}}');
  });

  test('parseTerms reads the terms, leaving out incomplete ones', () {
    expect(
      parseTerms(
        'Sure:\n```json\n{"terms": [{"source": "ミーナ", "target": "Mina", '
        '"note": "girl"}, {"source": "x"}, {"source": " アデル ", '
        '"target": "Adel"}]}\n```',
      ).map((e) => '${e.source}=${e.target}:${e.note}'),
      ['ミーナ=Mina:girl', 'アデル=Adel:'],
    );
    expect(parseTerms('[]'), isEmpty);
    expect(parseTerms('{"terms": []}'), isEmpty);
    expect(() => parseTerms('none'), throwsFormatException);
    expect(glossaryPrompt('Indonesian', comic: 'X'), contains('"X"'));
  });

  test('translatePrompt carries the style, the comic and the notes', () {
    final prompt = translatePrompt(
      'Indonesian',
      comic: 'Kuro Homura',
      notes: 'pakai gue/lo',
    );
    expect(prompt, contains('aku/kamu'));
    expect(prompt, contains('never gue/lo'));
    expect(prompt, contains('"Kuro Homura"'));
    expect(prompt, contains('pakai gue/lo'));
    final plain = translatePrompt('Japanese');
    expect(plain, isNot(contains('The comic')));
    expect(plain, isNot(contains('The reader asks')));
  });

  test('notes change the cache key, the comic does not', () {
    const a = TranslatorConfig(
      baseUrl: 'u',
      apiKey: '',
      model: 'm',
      language: 'Indonesian',
    );
    const b = TranslatorConfig(
      baseUrl: 'u',
      apiKey: '',
      model: 'm',
      language: 'Indonesian',
      notes: 'pakai gue/lo',
    );
    expect(a.cacheTag, isNot(b.cacheTag));
    expect(a.forComic('X').cacheTag, a.cacheTag);
  });

  test('the manga model reads Japanese only, and keys its own cache', () {
    const standard = TranslatorConfig(
      baseUrl: 'u',
      apiKey: '',
      model: 'm',
      language: 'Indonesian',
      autoScript: true,
    );
    // Japanese is read with the manga model; its pages get their own keys.
    final ja = standard.forComic('X', sourceLanguage: 'ja');
    expect(ja.reader, OcrModel.manga);
    expect(ja.ocrTag, '|manga');
    expect(ja.joined(true).reader, OcrModel.manga);
    // Chinese, unknown and the other scripts keep the standard model.
    expect(standard.ocrTag, isEmpty);
    for (final lang in ['zh', 'ko', 'en', null]) {
      expect(
        standard.forComic('X', sourceLanguage: lang).reader,
        OcrModel.standard,
      );
    }
  });

  test('noThinking per server', () {
    expect(noThinking('https://api.deepseek.com/v1'), {
      'thinking': {'type': 'disabled'},
    });
    expect(noThinking('https://api.anthropic.com/v1'), isEmpty);
    expect(noThinking('https://api.openai.com/v1'), {
      'reasoning_effort': 'none',
    });
  });

  group('separateBubbles', () {
    const bounds = ui.Rect.fromLTWH(0, 0, 400, 400);

    test('moves two grown boxes apart, keeping their lettering covered', () {
      // Lettering 20 apart; each box grew 20 towards the other.
      const la = ui.Rect.fromLTWH(100, 100, 60, 40);
      const lb = ui.Rect.fromLTWH(180, 100, 60, 40);
      final r = separateBubbles(
        [
          const ui.Rect.fromLTRB(80, 100, 180, 140),
          const ui.Rect.fromLTRB(160, 100, 260, 140),
        ],
        [la, lb],
        bounds: bounds,
      );
      expect(r[0].right, lessThanOrEqualTo(r[1].left));
      expect(r[0].contains(la.topLeft) && r[0].right >= la.right, isTrue);
      expect(r[1].left, lessThanOrEqualTo(lb.left));
      expect(r[1].right, greaterThanOrEqualTo(lb.right));
    });

    test('leaves boxes apart as they are', () {
      final boxes = [
        const ui.Rect.fromLTWH(0, 0, 50, 50),
        const ui.Rect.fromLTWH(100, 0, 50, 50),
      ];
      expect(separateBubbles(boxes, boxes, bounds: bounds), boxes);
    });
  });

  group('bubbleEllipse', () {
    test('goes around the box inside a round balloon', () {
      const box = ui.Rect.fromLTWH(60, 70, 80, 60);
      const balloon = ui.Rect.fromLTWH(0, 0, 200, 200);
      final oval = bubbleEllipse(box, balloon, const [])!;
      expect(oval.center, box.center);
      // The box's corners are inside the ellipse.
      final a = oval.width / 2, b = oval.height / 2;
      final w = box.width / 2, h = box.height / 2;
      expect((w / a) * (w / a) + (h / b) * (h / b), lessThanOrEqualTo(1.0001));
      expect(balloon.contains(oval.topLeft), isTrue);
    });

    test('a rounded box without a balloon, or with no room', () {
      const box = ui.Rect.fromLTWH(10, 10, 80, 60);
      expect(bubbleEllipse(box, null, const []), isNull);
      expect(bubbleEllipse(box, box.inflate(2), const []), isNull);
    });

    test('a rounded box when the ellipse would cover a neighbour', () {
      const box = ui.Rect.fromLTWH(60, 70, 80, 60);
      const balloon = ui.Rect.fromLTWH(0, 0, 200, 200);
      expect(
        bubbleEllipse(box, balloon, const [ui.Rect.fromLTWH(141, 70, 20, 20)]),
        isNull,
      );
    });
  });

  group('layoutBubble', () {
    const bounds = ui.Rect.fromLTWH(0, 0, 800, 1200);

    test('covers the lettering and stays in the image', () {
      const area = ui.Rect.fromLTWH(100, 100, 200, 300);
      final b = layoutBubble(area, 'Halo', bounds: bounds);
      expect(b.rect.width, greaterThan(area.width));
      expect(b.rect.contains(area.center), isTrue);
      expect(b.fontSize, inInclusiveRange(9, 18));
      final edge = layoutBubble(
        const ui.Rect.fromLTWH(0, 0, 200, 100),
        'Halo',
        bounds: bounds,
      );
      expect(edge.rect.left, 0);
      expect(edge.rect.top, 0);
    });

    test('a long line in a tiny box grows the bubble, not below 9', () {
      const area = ui.Rect.fromLTWH(400, 600, 30, 20);
      final b = layoutBubble(
        area,
        'Aku kagum kau bisa melakukannya tanpa rasa malu.',
        bounds: bounds,
      );
      expect(b.fontSize, 9);
      expect(b.rect.width, greaterThan(60));
      expect(b.rect.height, greaterThan(40));
      expect((b.rect.center - area.center).distance, lessThan(1));
    });

    test('in a balloon, the text takes the room it needs inside it', () {
      // Narrow columns in a wide round balloon.
      const area = ui.Rect.fromLTWH(400, 300, 60, 200);
      const balloon = ui.Rect.fromLTWH(320, 260, 220, 280);
      const text = 'SYUKURLAH POKOKNYA!!';
      final b = layoutBubble(
        area,
        text,
        bounds: bounds,
        maxFontSize: 14,
        minFontSize: 10,
        balloon: balloon,
      );
      // The full size, in a box around the lettering, inside the balloon.
      expect(b.fontSize, 14);
      expect(b.rect.contains(area.center), isTrue);
      expect(b.rect.width, greaterThan(area.width));
      final inside = ui.Rect.fromCenter(
        center: balloon.center,
        width: balloon.width * 0.78,
        height: balloon.height * 0.78,
      ).expandToInclude(area.inflate(2));
      expect(inside.inflate(0.5).contains(b.rect.topLeft), isTrue);
      expect(inside.inflate(0.5).contains(b.rect.bottomRight), isTrue);
      // Text that fits the lettering's box keeps it.
      final small = layoutBubble(
        area,
        'YA',
        bounds: bounds,
        maxFontSize: 14,
        balloon: balloon,
      );
      expect(small.rect, area.inflate(2));
    });

    test('a box grows up to the lettering next to it, and away from it', () {
      // Two blocks side by side in one wide balloon.
      const area = ui.Rect.fromLTWH(200, 300, 60, 200);
      const next = ui.Rect.fromLTWH(275, 300, 60, 200);
      const balloon = ui.Rect.fromLTWH(80, 260, 320, 280);
      final b = layoutBubble(
        area,
        'SYUKURLAH POKOKNYA!!',
        bounds: bounds,
        maxFontSize: 14,
        minFontSize: 10,
        balloon: balloon,
        avoid: const [next],
      );
      // To the middle of the gap: the other may grow as far towards it.
      expect(
        b.rect.right,
        lessThanOrEqualTo((area.right + 2 + next.left) / 2 - 2 + 0.01),
      );
      expect(b.rect.left, lessThan(area.left - 20));
      expect(b.fontSize, 14);
    });

    test('two balloons side by side, each growing, never cover each other', () {
      // Narrow columns of Japanese in two balloons that touch: each
      // translation needs more room than its lettering.
      const left = ui.Rect.fromLTWH(200, 300, 40, 200);
      const right = ui.Rect.fromLTWH(270, 300, 40, 200);
      const leftBalloon = ui.Rect.fromLTWH(150, 270, 140, 260);
      const rightBalloon = ui.Rect.fromLTWH(220, 270, 140, 260);
      const text = 'KALAU UDAH BANYAK YANG MERHATIIN KITA BISA LANJUT';
      final a = layoutBubble(
        left,
        text,
        bounds: bounds,
        maxFontSize: 14,
        balloon: leftBalloon,
        avoid: const [right],
      );
      final b = layoutBubble(
        right,
        text,
        bounds: bounds,
        maxFontSize: 14,
        balloon: rightBalloon,
        avoid: const [left],
      );
      expect(a.rect.right, lessThanOrEqualTo(b.rect.left));
    });

    test('vertical writing widens its box before its letters shrink', () {
      // Columns of a tall balloon; the translation's words are wider than
      // they are at the size asked for (the test font's letters are 1 em
      // wide: 10 letters, 140 px at 14).
      const area = ui.Rect.fromLTWH(400, 300, 100, 300);
      const text = 'SYUKURLAH POKOKNYA!!';
      final flat = layoutBubble(
        area,
        text,
        bounds: bounds,
        maxFontSize: 20,
        minFontSize: 14,
      );
      final tall = layoutBubble(
        area,
        text,
        bounds: bounds,
        maxFontSize: 20,
        minFontSize: 14,
        vertical: true,
      );
      expect(flat.fontSize, lessThan(14));
      expect(flat.rect.width, lessThan(area.width + 5));
      expect(tall.fontSize, greaterThanOrEqualTo(14));
      expect(tall.rect.width, greaterThan(area.width + 5));
      expect(tall.rect.width, lessThanOrEqualTo(area.width * 1.8 + 5));
      expect(tall.rect.height, closeTo(flat.rect.height, 1));
      expect((tall.rect.center - area.center).distance, lessThan(1));
    });
  });

  test('bubbleFontSizes follow the original letters', () {
    // Letters 2.5 % of the page wide, shown 800 px wide: 16 px.
    final sizes = bubbleFontSizes(0.025, 800);
    expect(sizes.max, closeTo(16, 1e-9));
    expect(sizes.min, closeTo(11.2, 1e-9));
    // Unknown: the page's usual size.
    expect(bubbleFontSizes(null, 800).max, bubbleMaxFontSize(800));
    // Huge letters are capped.
    expect(bubbleFontSizes(0.2, 800).max, 28);
  });

  test('every font\'s capitals stand as tall, at the reader\'s text size', () {
    final patrick = bubbleFontSizes(
      0.025,
      800,
      capHeight: capHeightOf(FontFamily.patrickHandSC),
    );
    final komika = bubbleFontSizes(
      0.025,
      800,
      capHeight: capHeightOf(FontFamily.komikaHand),
    );
    // Komika Hand's capitals are taller at one size: lettered smaller.
    expect(komika.max, lessThan(patrick.max * 0.85));
    expect(
      komika.max * capHeightOf(FontFamily.komikaHand),
      closeTo(patrick.max * capHeightOf(FontFamily.patrickHandSC), 1e-9),
    );
    // An imported font: a usual height.
    expect(capHeightOf('/fonts/mine.ttf'), 0.7);
    // Larger text.
    expect(
      bubbleFontSizes(0.025, 800, scale: 1.15).max,
      closeTo(patrick.max * 1.15, 1e-9),
    );
  });

  test('watermarks and blocks without letters are not translated', () {
    expect(isWatermark('VORTEXSCANS.COM'), isTrue);
    expect(isWatermark('www.asura-scans.net/'), isTrue);
    expect(isWatermark('Go to the site.'), isFalse);
    expect(isWatermark('WAIT... WHAT?'), isFalse);
    final blocks = groupLines(const [
      OcrLine(rect: ui.Rect.fromLTWH(50, 0, 120, 28), text: 'VORTEXSCANS.COM'),
      OcrLine(rect: ui.Rect.fromLTWH(40, 50, 400, 35), text: 'KALAU AKU BISA'),
      OcrLine(rect: ui.Rect.fromLTWH(500, 400, 26, 23), text: '2'),
      OcrLine(rect: ui.Rect.fromLTWH(500, 600, 40, 23), text: '...!?'),
    ]);
    expect(blocks.map((b) => b.text), ['KALAU AKU BISA']);
  });

  test('credits are not translated, nor a credits page at all', () {
    OcrBlock block(String text) =>
        OcrBlock(rect: ui.Rect.zero, text: text, letterSize: 20);
    expect(isCredit('TL: Kuro  PR: Yami'), isTrue);
    expect(isCredit('JOIN OUR DISCORD FOR EARLY CHAPTERS'), isTrue);
    expect(isCredit('Support us on Ko-fi'), isTrue);
    expect(isCredit('READ ONLY AT VORTEXSCANS.COM'), isTrue);
    expect(isCredit('ASURASCANS'), isTrue);
    expect(isCredit('flamecomics'), isTrue);
    expect(isCredit('Wait... Mr. Kim?'), isFalse);
    expect(isCredit('I read comics too.'), isFalse);
    expect(isCredit('THE COMMON DORMITORY GHOST INCIDENT'), isFalse);
    expect(isCredit("I'll translate it for you."), isFalse);
    expect(isCredit('TOP STUDENT?'), isFalse);
    expect(
      storyBlocks([
        block('WAIT!'),
        block('Join our Discord!'),
      ], pageWidth: 600).map((b) => b.text),
      ['WAIT!'],
    );
    expect(
      storyBlocks([
        block('CHAPTER 12'),
        block('Translator: Kuro'),
        block('Typesetter: Yami'),
      ], pageWidth: 600),
      isEmpty,
    );
  });

  test('sound effects drawn in the art are not translated', () {
    OcrBlock block(String text, double size) =>
        OcrBlock(rect: ui.Rect.zero, text: text, letterSize: size);
    // From a real page 576 px wide: 하아 read as "Of Of", 150 px tall.
    final kept = storyBlocks([
      block('STEPPING IN NOW IS SUICIDE, BUT..', 66),
      block('Of Of', 150),
      block('KALAU AKU BISA MENAHAN MEREKA SAMPAI EVE BANGUN', 32),
      block('HUH?', 30),
    ], pageWidth: 576);
    expect(kept.map((b) => b.text), [
      'STEPPING IN NOW IS SUICIDE, BUT..',
      'KALAU AKU BISA MENAHAN MEREKA SAMPAI EVE BANGUN',
      'HUH?',
    ]);
    // Alone on its page, still too big for a balloon.
    expect(storyBlocks([block('BOOM!', 120)], pageWidth: 576), isEmpty);
    // A long line in big letters is a title or a shout, not a sound.
    expect(
      storyBlocks([
        block('WHAT DO YOU THINK YOU ARE DOING', 90),
      ], pageWidth: 576),
      hasLength(1),
    );
  });

  test('request errors say what went wrong, with the server\'s reason', () {
    // Mistral: the reason at the top level.
    expect(
      llmErrorMessage(
        status: 429,
        data: {'message': 'Requests rate limit exceeded'},
      ),
      '${AppText.t.translateErrorRateLimit} (429)\n'
      'Requests rate limit exceeded',
    );
    // OpenAI: under "error".
    expect(
      llmErrorMessage(
        status: 401,
        data: {
          'error': {'message': 'Incorrect API key provided'},
        },
      ),
      '${AppText.t.translateErrorKey} (401)\nIncorrect API key provided',
    );
    // FastAPI's list of details, and JSON sent as text.
    expect(
      llmErrorMessage(
        status: 422,
        data: '{"detail": [{"msg": "field required"}]}',
      ),
      '${AppText.t.translateErrorRefused} (422)\nfield required',
    );
    // An HTML error page says nothing useful.
    expect(
      llmErrorMessage(status: 502, data: '<html>Bad gateway</html>'),
      '${AppText.t.translateErrorServer} (502)',
    );
    expect(
      llmErrorMessage(type: DioExceptionType.connectionError),
      AppText.t.translateErrorConnection,
    );
  });

  test('a number left out of the answer is told apart from a dropped one', () {
    expect(parseAnswer('{"1": "Halo", "2": ""}', 3), ['Halo', '', null]);
    expect(parseTranslations('{"1": "Halo", "2": ""}', 3), ['Halo', '', '']);
    expect(parseAnswer('["a"]', 2), ['a', null]);
  });

  test('a block on a dark background stays dark when stored', () {
    final block = groupLines(const [
      OcrLine(rect: ui.Rect.fromLTWH(0, 0, 100, 20), text: 'ONE', dark: true),
      OcrLine(rect: ui.Rect.fromLTWH(0, 24, 100, 20), text: 'TWO', dark: true),
      OcrLine(rect: ui.Rect.fromLTWH(0, 48, 100, 20), text: 'END'),
    ]).single;
    expect(block.dark, isTrue);
    const stored = TextBlock(
      left: 0,
      top: 0,
      right: 1,
      bottom: 1,
      text: 'x',
      dark: true,
    );
    expect(TextBlock.fromJson(stored.toJson()).dark, isTrue);
    expect(
      TextBlock.fromJson(
        const TextBlock(
          left: 0,
          top: 0,
          right: 1,
          bottom: 1,
          text: 'x',
        ).toJson(),
      ).dark,
      isFalse,
    );
  });

  test('a block knows the size of its letters and keeps it stored', () {
    final block = groupLines(const [
      OcrLine(rect: ui.Rect.fromLTWH(0, 0, 100, 20), text: 'ONE'),
      OcrLine(rect: ui.Rect.fromLTWH(0, 24, 100, 22), text: 'TWO'),
    ]).single;
    expect(block.letterSize, 22);
    const stored = TextBlock(
      left: 0,
      top: 0,
      right: 1,
      bottom: 1,
      text: 'x',
      letterSize: 0.03,
    );
    expect(TextBlock.fromJson(stored.toJson()).letterSize, 0.03);
  });

  test('bubbleMaxFontSize follows the page width', () {
    expect(bubbleMaxFontSize(400), closeTo(10, 1e-9));
    expect(bubbleMaxFontSize(200), 9);
    expect(bubbleMaxFontSize(1200), 16);
  });

  group('TranslatorConfig', () {
    test('normalizes the base URL', () {
      expect(
        TranslatorConfig.normalizeBaseUrl(' api.openai.com/v1/ '),
        'https://api.openai.com/v1',
      );
      expect(
        TranslatorConfig.normalizeBaseUrl(
          'http://localhost:11434/v1/chat/completions',
        ),
        'http://localhost:11434/v1',
      );
      expect(TranslatorConfig.normalizeBaseUrl('  '), '');
    });

    test('defaults the language to the app language', () {
      const s = AppSettings(language: AppLanguage.indonesian);
      expect(TranslatorConfig.fromSettings(s).language, 'Indonesian');
      expect(
        TranslatorConfig.fromSettings(s.copyWith(translateLanguage: 'Japanese'))
            .language,
        'Japanese',
      );
    });

    test('reads the OCR script, Japanese/Chinese by default', () {
      const s = AppSettings();
      expect(TranslatorConfig.fromSettings(s).script, OcrScript.cjk);
      expect(
        TranslatorConfig.fromSettings(s.copyWith(translateScript: 'korean'))
            .script,
        OcrScript.korean,
      );
      expect(OcrScript.parse('unknown'), OcrScript.cjk);
    });

    test('auto reads by the source language', () {
      expect(OcrScript.forLanguage('ja'), OcrScript.cjk);
      expect(OcrScript.forLanguage('zh-hant'), OcrScript.cjk);
      expect(OcrScript.forLanguage('ko'), OcrScript.korean);
      expect(OcrScript.forLanguage('en'), OcrScript.english);
      expect(OcrScript.forLanguage('es'), OcrScript.latin);
      expect(
        OcrScript.english.detectSide,
        greaterThan(OcrScript.cjk.detectSide),
      );
      expect(OcrScript.forLanguage('id'), OcrScript.latin);
      expect(OcrScript.forLanguage('all'), OcrScript.cjk);
      expect(OcrScript.forLanguage(null), OcrScript.cjk);
      final auto = TranslatorConfig.fromSettings(const AppSettings());
      expect(auto.autoScript, isTrue);
      expect(
        auto.forComic('X', sourceLanguage: 'en').script,
        OcrScript.english,
      );
      final fixed = TranslatorConfig.fromSettings(
        const AppSettings(translateScript: 'korean'),
      );
      expect(
        fixed.forComic('X', sourceLanguage: 'en').script,
        OcrScript.korean,
      );
    });

    test('Google Translate: languages and its answer', () {
      expect(googleSource('ja'), 'ja');
      expect(googleSource('pt-br'), 'pt');
      expect(googleSource('zh'), 'zh-CN');
      expect(googleSource('zh-hk'), 'zh-TW');
      expect(googleSource('all'), 'auto');
      expect(googleSource(''), 'auto');
      expect(googleTarget('Indonesian'), 'id');
      expect(googleTarget('Chinese (Simplified)'), 'zh-CN');
      expect(googleTarget('Klingon'), isNull);
      expect(parseGoogleTranslations(['Tunggu!', 'Siapa?']), [
        'Tunggu!',
        'Siapa?',
      ]);
      expect(
        parseGoogleTranslations([
          ['Tunggu!', 'ja'],
          [' Hai ', 'en'],
        ]),
        ['Tunggu!', 'Hai'],
      );
      for (final engine in ['google', 'mlkit']) {
        final config = TranslatorConfig.configured(
          AppSettings(translateEngine: engine),
        )!.forComic('X', sourceLanguage: 'ja');
        expect(config.googleTranslate, isTrue);
        expect(config.cacheTag, startsWith('google:ja|'));
      }
    });

    test('configured only with a server and a model', () {
      const ready = AppSettings(
        translateBaseUrl: 'http://localhost:11434/v1',
        translateModel: 'qwen3:4b',
      );
      expect(TranslatorConfig.configured(ready), isNotNull);
      expect(
        TranslatorConfig.configured(ready.copyWith(translateModel: '')),
        isNull,
      );
      expect(TranslatorConfig.configured(const AppSettings()), isNull);
    });
  });

  group('fill colour', () {
    /// A [w] × [h] RGBA image whose pixel at (x, y) is [at]'s.
    Uint8List image(int w, int h, List<int> Function(int x, int y) at) {
      final rgba = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final p = at(x, y);
          rgba.setAll((y * w + x) * 4, [...p, 255]);
        }
      }
      return rgba;
    }

    const box = ui.Rect.fromLTWH(0, 0, 96, 24);

    test('a tinted balloon with letters is flat, in its colour', () {
      // Cream, with a stroke every 5 px down the line.
      final rgba = image(
        96,
        24,
        (x, y) => x % 5 == 0 ? [10, 10, 10] : [250, 240, 200],
      );
      final b = sampleBackground(rgba, 96, 24, box);
      expect(b.flat, isTrue);
      expect(b.color, const ui.Color(0xFFFAF0C8));
    });

    test('screentone is not flat', () {
      final rgba = image(
        96,
        24,
        (x, y) => (x ~/ 2 + y ~/ 2).isEven ? [30, 30, 30] : [230, 230, 230],
      );
      expect(sampleBackground(rgba, 96, 24, box).flat, isFalse);
    });

    test('lettering reads on its fill', () {
      expect(bubbleInk(const ui.Color(0xFFFAF0C8)), const ui.Color(0xFF000000));
      expect(bubbleInk(const ui.Color(0xFF202040)), const ui.Color(0xFFFFFFFF));
    });

    test('a block takes its lines\' usual colour, and keeps it stored', () {
      const cream = ui.Color(0xFFFAF0C8);
      final blocks = groupLines([
        const OcrLine(
          rect: ui.Rect.fromLTWH(10, 10, 80, 20),
          text: 'HELLO',
          background: cream,
          flat: true,
        ),
        const OcrLine(
          rect: ui.Rect.fromLTWH(10, 32, 80, 20),
          text: 'THERE',
          background: ui.Color(0xFFF8EEC6),
          flat: true,
        ),
        const OcrLine(
          rect: ui.Rect.fromLTWH(10, 54, 80, 20),
          text: 'FRIEND',
          background: cream,
          flat: false,
        ),
      ]);
      expect(blocks, hasLength(1));
      expect(blocks.single.background, cream);
      expect(blocks.single.flat, isTrue);

      final stored = TextBlock.fromJson(
        TextBlock(
          left: 0,
          top: 0,
          right: 1,
          bottom: 1,
          text: 'Halo',
          background: cream.toARGB32(),
          flat: true,
        ).toJson(),
      );
      expect(stored.background, cream.toARGB32());
      expect(stored.flat, isTrue);
      const old = TextBlock(left: 0, top: 0, right: 1, bottom: 1, text: 'x');
      expect(TextBlock.fromJson(old.toJson()).background, isNull);
    });
  });
}

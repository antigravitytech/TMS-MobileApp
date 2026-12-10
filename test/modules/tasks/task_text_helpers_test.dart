import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/task_mentions.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task_markdown.dart';

TextEditingValue _typed(String text) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: text.length),
);

void main() {
  const ada = TaskPerson('u1', 'Ada Obi');
  const bayo = TaskPerson('u2', 'Bayo Adams');
  const chidi = TaskPerson('u3', 'Chidi Okafor');

  group('mentions', () {
    test('finds the word being typed after @', () {
      expect(mentionAt(_typed('Hi @ad')), (query: 'ad', start: 3));
      expect(mentionAt(_typed('@')), (query: '', start: 0));
      expect(mentionAt(_typed('mail me@ad')), isNull);
      expect(mentionAt(_typed('Hi @ada done')), isNull);
    });

    test('puts name starts before other matches', () {
      expect(mentionMatches([bayo, ada, chidi], 'ad'), [bayo, ada]);
      expect(mentionMatches([bayo, ada, chidi], 'kaf'), [chidi]);
      expect(mentionMatches([ada, bayo, chidi], '', limit: 2), [ada, bayo]);
    });

    test('inserts the name and keeps only people still mentioned', () {
      final value = _typed('Thanks @ad');
      final at = mentionAt(value)!;
      final next = insertMention(value, at, ada);
      expect(next.text, 'Thanks @Ada Obi ');
      expect(next.selection.baseOffset, next.text.length);
      expect(mentionedIds(next.text, [ada, bayo, ada]), ['u1']);
    });
  });

  group('description images', () {
    test('splits text and images, upgrading http to https', () {
      final parts = descriptionParts(
        'Before\n![shot](http://api.example.com/file/view/9/)\nAfter',
      );
      expect(parts, hasLength(3));
      expect((parts[0] as DescriptionText).text, 'Before');
      final image = parts[1] as DescriptionImage;
      expect(image.alt, 'shot');
      expect(image.url.toString(), 'https://api.example.com/file/view/9/');
      expect((parts[2] as DescriptionText).text, 'After');
    });

    test('leaves relative or odd links as text', () {
      final parts = descriptionParts('See ![x](/local.png)');
      expect(parts, hasLength(1));
      expect((parts.single as DescriptionText).text, 'See ![x](/local.png)');
    });
  });
}

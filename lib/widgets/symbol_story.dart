import 'package:flutter/material.dart';

import '../core/constants/tile_data.dart';
import '../core/theme/app_text_styles.dart';
import 'adinkra_divider.dart';

// Proverb: https://www.neaonnim.com/blog/why-nea-onnim
// Cloth printing: https://smarthistory.org/adinkra-cloth/
// The scenes and questions are original reflections, not traditional sayings.
typedef _Story = ({String lead, String scene, String question});

const _stories = <String, _Story>{
  'nea_onnim': (
    lead:
        'Even a master cloth printer in Ghana once held a stamp for the very first time.',
    scene:
        'Imagine your first day printing Adinkra cloth in Ntonso, Ghana. You lift the calabash stamp and one corner of the pattern is faint. Someone beside you shows you how to press it evenly. This time, every line comes through.\n\nThink of all the hands that had to learn that small movement before someone could teach it to you.',
    question: 'Who made it easy for you to say “I don’t know”?',
  ),
  'nkyinkyim': (
    lead:
        'Trace the turns in this symbol. How many times has your own path changed?',
    scene:
        'Picture a dressmaker cutting a new pattern. There’s less cloth than she thought. She turns a piece sideways, moves a seam and finds room for a pocket. Later, it’s the pocket you love most.',
    question: 'What did a change of plans make possible for you?',
  ),
  'nsoromma': (
    lead:
        'Look up at the evening sky. Is there a star you always look for first?',
    scene:
        'Imagine a child in Accra pointing out the first star of the evening. Years later, far from home, that same child looks up and remembers the person who stood beside them.',
    question: 'Who helps you feel cared for, even from far away?',
  ),
  'odo_nnyew_fie_kwan': (
    lead: 'Sometimes love sounds like a familiar voice asking if you’ve eaten.',
    scene:
        'You arrive home long after supper. Someone has covered a plate for you. They knew you would be late, and they knew you would be hungry. In that small act, you can feel what it means to belong.',
    question: 'What small gesture says “welcome home” to you?',
  ),
  'akoma': (
    lead: 'Think of the breath you take before answering someone you love.',
    scene:
        'A friend says something that hurts. You have a sharp answer ready, but you wait. In the quiet, your friend begins again. This time you hear the worry beneath the words.',
    question: 'When has someone given you that extra moment?',
  ),
  'akoma_ntoaso': (
    lead:
        'Two hearts linked together. Think of someone who listens until you feel understood.',
    scene:
        'Two sisters remember the same childhood afternoon differently. One remembers the laughter. The other remembers being left out. For the first time, they sit together long enough to hear both stories.',
    question: 'Whose side of a familiar story would you like to hear?',
  ),
  'ananse_ntentan': (
    lead:
        'Follow a single thread in the spider’s web and see how many others it touches.',
    scene:
        'Think of a story about Ananse, the clever spider. One person tells it, another adds a funny voice, and a child remembers it well enough to tell a friend. Like a web, the story grows with each connection.',
    question: 'Whose voice do you hear when you remember a favourite story?',
  ),
  'sankofa2': (
    lead:
        'What would you reach back for if you could bring one thing from home with you?',
    scene:
        'You’ve cooked this soup a dozen times, but something is missing. You call home. “Did you roast the pepper first?” A few minutes later, the whole kitchen smells like Sunday again.',
    question: 'What would you love to learn from someone older than you?',
  ),
  'akoko_nan': (
    lead:
        'Watch a hen walk among her chicks. The same feet that guide them can step on them.',
    scene:
        'A child reaches for a hot pot. A parent calls out sharply, then draws the child close and shows them where it’s safe to stand. The warning lasts a second. The lesson stays.',
    question: 'What advice did you only recognise as love years later?',
  ),
};

class SymbolStoryButton extends StatelessWidget {
  const SymbolStoryButton({super.key, required this.tile, this.color});

  final TileDefinition tile;
  final Color? color;

  static String? introduction(TileDefinition tile) => _stories[tile.id]?.lead;

  @override
  Widget build(BuildContext context) {
    final story = _stories[tile.id];
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: color),
      icon: const Icon(Icons.menu_book_rounded, size: 20),
      label: Text(
        story == null ? 'How Adinkra cloth is made' : 'Read the story',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: color ?? Theme.of(context).colorScheme.primary,
        ),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: const Color(0xfffff1d3),
        constraints: const BoxConstraints(maxWidth: 520),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (context) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: _reading(context, story),
          ),
        ),
      ),
    );
  }

  Widget _reading(BuildContext context, _Story? story) {
    const ink = Color(0xff392015);
    const rust = Color(0xff903b14);
    final body = AppTextStyles.bodyLarge.copyWith(
      color: ink,
      height: 1.48,
      fontSize: 17,
    );
    final emphasis = body.copyWith(color: rust, fontWeight: FontWeight.w800);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'ADINKRA  ◆  GHANA',
                style: AppTextStyles.labelSmall.copyWith(
                  color: rust,
                  fontSize: 13,
                  letterSpacing: 2,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Close story',
              color: ink,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        Text(
          story == null ? 'Adinkra cloth' : tile.name,
          textAlign: TextAlign.center,
          style: AppTextStyles.archiveDisplayMedium.copyWith(
            color: ink,
            fontSize: 28,
          ),
        ),
        const AdinkraDivider(symbol: '◆', height: 32),
        if (tile.id == 'nea_onnim') ...[
          Text('Akan proverb', style: body),
          Text(
            '“Nea onnim no sua a, ohu.”',
            style: emphasis.copyWith(fontSize: 21),
            textAlign: TextAlign.center,
          ),
          Text(
            'Anyone who doesn’t know can learn.',
            style: body,
            textAlign: TextAlign.center,
          ),
        ] else if (story != null)
          Text(story.lead, style: emphasis, textAlign: TextAlign.center),
        const SizedBox(height: 18),
        Text(
          story?.scene ??
              'In Ntonso, Ghana, cloth printers carve designs into pieces of dried calabash. A printer dips a stamp in dye, presses it onto the cloth and lifts it away. One impression at a time, rows of symbols take shape.\n\nImagine choosing the designs for someone dear to you. You’ve already picked ${tile.name}. What would you place beside it?',
          style: body,
        ),
        const SizedBox(height: 20),
        Text(
          story?.question ?? 'What would you want the cloth to say?',
          style: emphasis,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

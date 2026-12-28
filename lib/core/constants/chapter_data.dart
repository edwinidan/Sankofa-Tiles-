import 'level_data.dart';

class ChapterDefinition {
  const ChapterDefinition({
    required this.index,
    required this.title,
    required this.levelStart,
    required this.levelEnd,
    required this.featuredSymbol,
    required this.meaning,
    this.rewardTransactionId,
    this.landmark,
    this.location,
  });

  final int index;
  // Keep the original campaign title for level data and legacy chapters.
  final String title;
  final String? landmark;
  final String? location;
  String get destination => landmark ?? title;
  String get artwork => index == 1
      ? 'assets/menu/arch_pastel.png'
      : 'assets/menu/landmark_$index.webp';
  final int levelStart;
  final int levelEnd;
  final String featuredSymbol;
  final String meaning;

  /// New chapter endpoints use their own receipt so legacy ten-level chapter
  /// rewards cannot consume them. Null preserves existing transaction keys.
  final String? rewardTransactionId;

  bool containsLevel(int levelId) =>
      levelId >= levelStart && levelId <= levelEnd;

  List<LevelDefinition> get levels => kLevels
      .where((level) => level.id >= levelStart && level.id <= levelEnd)
      .toList(growable: false);
}

const kLegacyTenLevelChapters = [
  ChapterDefinition(
    index: 1,
    title: 'Kokrobite',
    levelStart: 1,
    levelEnd: 10,
    featuredSymbol: 'Sankofa',
    meaning:
        'Begin by the beach, where rhythm and community welcome the journey.',
  ),
  ChapterDefinition(
    index: 2,
    title: 'Ada Foah',
    levelStart: 11,
    levelEnd: 20,
    featuredSymbol: 'Nyansapo',
    meaning: 'At the meeting of river and sea, learn to move with change.',
  ),
  ChapterDefinition(
    index: 3,
    title: 'Aburi',
    levelStart: 21,
    levelEnd: 30,
    featuredSymbol: 'Fawohodie',
    meaning: 'Climb the cool green hills and gather wisdom among the gardens.',
  ),
  ChapterDefinition(
    index: 4,
    title: 'Axim',
    levelStart: 31,
    levelEnd: 40,
    featuredSymbol: 'Dwennimmen',
    meaning: 'Follow the western shoreline where history and community endure.',
  ),
  ChapterDefinition(
    index: 5,
    title: 'Akosombo',
    levelStart: 41,
    levelEnd: 50,
    featuredSymbol: 'Gye Nyame',
    meaning: 'Pause beside the great lake and unlock each knot with patience.',
  ),
  ChapterDefinition(
    index: 6,
    title: 'Elmina',
    levelStart: 51,
    levelEnd: 60,
    featuredSymbol: 'Akoma Ntoaso',
    meaning: 'Listen by the historic harbor; what is heard becomes wisdom.',
  ),
  ChapterDefinition(
    index: 7,
    title: 'Winneba',
    levelStart: 61,
    levelEnd: 70,
    featuredSymbol: 'Dwennimmen',
    meaning:
        'Carry courage along the festival coast and protect memory with honor.',
  ),
  ChapterDefinition(
    index: 8,
    title: 'Ho',
    levelStart: 71,
    levelEnd: 80,
    featuredSymbol: 'Nsoromma',
    meaning: 'Climb toward the Volta highlands with faith and steady focus.',
  ),
  ChapterDefinition(
    index: 9,
    title: 'Wa',
    levelStart: 81,
    levelEnd: 90,
    featuredSymbol: 'Woforo Dua Pa A',
    meaning: 'Under northern moonlight, old courtyards keep quiet watch.',
  ),
  ChapterDefinition(
    index: 10,
    title: 'Bolgatanga',
    levelStart: 91,
    levelEnd: 100,
    featuredSymbol: 'Sankofa',
    meaning: 'Trace basket paths and painted walls where spirit moves quietly.',
  ),
  ChapterDefinition(
    index: 11,
    title: 'Cape Coast',
    levelStart: 101,
    levelEnd: 110,
    featuredSymbol: 'Mframadan',
    meaning: 'Stand by the Atlantic, remembering history beneath the stars.',
  ),
  ChapterDefinition(
    index: 12,
    title: 'Koforidua',
    levelStart: 111,
    levelEnd: 120,
    featuredSymbol: 'Bese Saka',
    meaning: 'Travel through eastern ridges where memory returns as renewal.',
  ),
  ChapterDefinition(
    index: 13,
    title: 'Techiman',
    levelStart: 121,
    levelEnd: 130,
    featuredSymbol: 'Nkyinkyim',
    meaning: 'Navigate a market crossroads where winding paths teach patience.',
  ),
  ChapterDefinition(
    index: 14,
    title: 'Sunyani',
    levelStart: 131,
    levelEnd: 140,
    featuredSymbol: 'Osram Ne Nsoromma',
    meaning:
        'Tend abundance in a green city known for calm and careful growth.',
  ),
  ChapterDefinition(
    index: 15,
    title: 'Obuasi',
    levelStart: 141,
    levelEnd: 150,
    featuredSymbol: 'Mate Masie',
    meaning: 'Search the golden hills with strength, humility, and care.',
  ),
  ChapterDefinition(
    index: 16,
    title: 'Amanfrom',
    levelStart: 151,
    levelEnd: 160,
    featuredSymbol: 'Adinkrahene',
    meaning:
        'Move through a growing city where daily paths become royal roads.',
  ),
  ChapterDefinition(
    index: 17,
    title: 'Sekondi-Takoradi',
    levelStart: 161,
    levelEnd: 170,
    featuredSymbol: 'Sunsum',
    meaning:
        'Follow the twin-city coast where trade, sea air, and industry meet.',
  ),
  ChapterDefinition(
    index: 18,
    title: 'Tamale',
    levelStart: 171,
    levelEnd: 180,
    featuredSymbol: 'Akofena',
    meaning: 'Cross the northern savanna with purpose, warmth, and resilience.',
  ),
  ChapterDefinition(
    index: 19,
    title: 'Kumasi',
    levelStart: 181,
    levelEnd: 190,
    featuredSymbol: 'Nyansapo',
    meaning: 'Walk the Ashanti heartland, guided by craft and wisdom.',
  ),
  ChapterDefinition(
    index: 20,
    title: 'Accra',
    levelStart: 191,
    levelEnd: 200,
    featuredSymbol: 'Sankofa',
    meaning:
        'Reach the capital, where old memory and new energy meet at journey’s end.',
  ),
];

/// Production journey chapters use the 20-level architecture reserved for the
/// 400-level campaign. Only chapters whose levels are currently implemented
/// are exposed here.
const kChapters = [
  ChapterDefinition(
    index: 1,
    title: 'Kokrobite to Ada Foah',
    levelStart: 1,
    levelEnd: 20,
    featuredSymbol: 'Sankofa',
    landmark: 'Independence Arch',
    location: 'Accra, Greater Accra',
    meaning:
        'Begin beneath the Black Star, a reminder of Ghana’s independence.',
  ),
  ChapterDefinition(
    index: 2,
    title: 'Aburi to Axim',
    levelStart: 21,
    levelEnd: 40,
    featuredSymbol: 'Nyansapo',
    landmark: 'Kwame Nkrumah Mausoleum',
    location: 'Memorial Park, Accra',
    meaning:
        'Pause by the reflecting pools at the resting place of Ghana’s first president.',
  ),
  ChapterDefinition(
    index: 3,
    title: 'Akosombo to Elmina',
    levelStart: 41,
    levelEnd: 60,
    featuredSymbol: 'Gye Nyame',
    landmark: 'Jamestown Lighthouse',
    location: 'Jamestown, Accra',
    meaning: 'Look out over the fishing harbour from the red and white tower.',
  ),
  ChapterDefinition(
    index: 4,
    title: 'Winneba to Ho',
    levelStart: 61,
    levelEnd: 80,
    featuredSymbol: 'Dwennimmen',
    landmark: 'National Theatre',
    location: 'Accra, Greater Accra',
    meaning:
        'Follow the sweeping curves of a home for Ghanaian music, dance and drama.',
  ),
  ChapterDefinition(
    index: 5,
    title: 'Wa to Bolgatanga',
    levelStart: 81,
    levelEnd: 100,
    featuredSymbol: 'Nsoromma',
    landmark: 'Aburi Botanical Gardens',
    location: 'Aburi, Eastern Region',
    meaning: 'Walk the avenue of palms in the cool air of the Akuapem hills.',
  ),
  ChapterDefinition(
    index: 6,
    title: 'Cape Coast to Koforidua',
    levelStart: 101,
    levelEnd: 120,
    featuredSymbol: 'Mframadan',
    landmark: 'Boti Falls',
    location: 'Yilo Krobo, Eastern Region',
    meaning: 'Watch two streams spill over the rock face into one pool.',
  ),
  ChapterDefinition(
    index: 7,
    title: 'Techiman to Sunyani',
    levelStart: 121,
    levelEnd: 140,
    featuredSymbol: 'Nkyinkyim',
    landmark: 'Akosombo Dam',
    location: 'Akosombo, Eastern Region',
    meaning: 'Trace the Volta River between the hills below Lake Volta.',
  ),
  ChapterDefinition(
    index: 8,
    title: 'Obuasi to Amanfrom',
    levelStart: 141,
    levelEnd: 160,
    featuredSymbol: 'Adinkrahene',
    landmark: 'Wli Waterfalls',
    location: 'Wli, Volta Region',
    meaning: 'Follow the forest trail to the cool spray of the lower falls.',
  ),
  ChapterDefinition(
    index: 9,
    title: 'Sekondi-Takoradi to Tamale',
    levelStart: 161,
    levelEnd: 180,
    featuredSymbol: 'Akofena',
    landmark: 'Mount Afadja',
    location: 'Volta Region',
    meaning: 'Climb above the treetops for a view of the rolling hills.',
  ),
  ChapterDefinition(
    index: 10,
    title: 'Kumasi to Accra',
    levelStart: 181,
    levelEnd: 200,
    featuredSymbol: 'Sankofa',
    landmark: 'Cape Coast Castle',
    location: 'Cape Coast, Central Region',
    meaning:
        'Remember the people held here and forced across the Atlantic in the slave trade.',
  ),
  ChapterDefinition(
    index: 11,
    title: 'The Journey Reopens',
    levelStart: 201,
    levelEnd: 220,
    featuredSymbol: 'Sankofa',
    landmark: 'Kakum Canopy Walkway',
    location: 'Kakum National Park, Central Region',
    meaning: 'Cross the suspended bridges high among the rainforest trees.',
  ),
  ChapterDefinition(
    index: 12,
    title: 'Living Memory',
    levelStart: 221,
    levelEnd: 240,
    featuredSymbol: 'Adinkrahene',
    landmark: 'Elmina Castle',
    location: 'Elmina, Central Region',
    meaning:
        'Honour the lives of those taken from this coast through the transatlantic slave trade.',
  ),
  ChapterDefinition(
    index: 13,
    title: 'Rivers of Counsel',
    levelStart: 241,
    levelEnd: 260,
    featuredSymbol: 'Nkyinkyim',
    landmark: 'Nzulezu Stilt Village',
    location: 'Lake Tadane, Western Region',
    meaning: 'Glide by canoe past homes built on stilts above the lake.',
  ),
  ChapterDefinition(
    index: 14,
    title: 'Forest of Ancestors',
    levelStart: 261,
    levelEnd: 280,
    featuredSymbol: 'Nyame Dua',
    landmark: 'Lake Bosomtwe',
    location: 'Ashanti Region',
    meaning: 'Take in the circle of green hills surrounding this crater lake.',
  ),
  ChapterDefinition(
    index: 15,
    title: 'Royal Roads',
    levelStart: 281,
    levelEnd: 300,
    featuredSymbol: 'Adinkrahene',
    landmark: 'Manhyia Palace Museum',
    location: 'Kumasi, Ashanti Region',
    meaning: 'Discover the stories of Asante royalty in the former palace.',
  ),
  ChapterDefinition(
    index: 16,
    title: 'Voices of the Drum',
    levelStart: 301,
    levelEnd: 320,
    featuredSymbol: 'Sankofa',
    landmark: 'Kintampo Waterfalls',
    location: 'Kintampo, Bono East Region',
    meaning: 'Follow the rushing water as it fans out across the rock steps.',
  ),
  ChapterDefinition(
    index: 17,
    title: 'Northern Weaves',
    levelStart: 321,
    levelEnd: 340,
    featuredSymbol: 'Osram ne Nsoromma',
    landmark: 'Larabanga Mosque',
    location: 'Larabanga, Savannah Region',
    meaning:
        'Notice the wooden beams that rise from the mosque’s sculpted earthen walls.',
  ),
  ChapterDefinition(
    index: 18,
    title: 'Festival of Light',
    levelStart: 341,
    levelEnd: 360,
    featuredSymbol: 'Nsoromma',
    landmark: 'Mole National Park',
    location: 'Savannah Region',
    meaning:
        'Watch elephants gather at the water’s edge in the late afternoon.',
  ),
  ChapterDefinition(
    index: 19,
    title: 'Still Waters',
    rewardTransactionId: 'chapter:19:level:380:complete',
    levelStart: 361,
    levelEnd: 380,
    featuredSymbol: 'Tabono',
    landmark: 'Paga Crocodile Pond',
    location: 'Paga, Upper East Region',
    meaning:
        'End the journey beside the crocodiles held sacred by the people of Paga.',
  ),
];

ChapterDefinition chapterForLevel(int levelId) {
  return kChapters.firstWhere(
    (chapter) => chapter.containsLevel(levelId),
    orElse: () => kChapters.first,
  );
}

bool isChapterFinalLevel(int levelId) {
  return kChapters.any((chapter) => chapter.levelEnd == levelId);
}

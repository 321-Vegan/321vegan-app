import '../../helpers/slug.dart';

/// A kind of step, block or link this version of the app doesn't know: one
/// added to the content for a later version.
class UnknownVeganuaryContent extends FormatException {
  const UnknownVeganuaryContent(super.message);
}

/// While reading content downloaded from the API (see
/// [VeganuaryWeek.fromRemoteJson]): what this version doesn't know is left
/// out instead of failing. Read with [VeganuaryWeek.fromJson] (the tests,
/// on a local copy), it's strict: a typo fails.
bool _skipUnknown = false;

/// Each of [items] read with [parse], leaving out the unknown ones of the
/// downloaded content.
List<T> _parseEach<T>(
    List<dynamic> items, T Function(Map<String, dynamic> json) parse) {
  final parsed = <T>[];
  for (final item in items) {
    try {
      parsed.add(parse(item as Map<String, dynamic>));
    } on UnknownVeganuaryContent {
      if (!_skipUnknown) rethrow;
    }
  }
  return parsed;
}

/// Content of the Veganuary course (31 days: 4 weeks of 7 days + 1 of 3),
/// downloaded from the API, one JSON per week (see VeganuaryService). A day
/// is a list of steps (pages shown one after the other: maybe a quiz, info
/// pages, an idée reçue, sometimes a recipe); each step type has its own
/// JSON shape, see [VeganuaryStep.fromJson].
class VeganuaryWeek {
  final int number;
  final String title;

  /// Asset shown next to the week title (e.g. the strawberry of week 1).
  final String? illustration;

  /// Assets in the bends of the path, beside the days, one every three
  /// days on alternating sides.
  final List<String> pathIllustrations;

  /// Banner of the week's card in the list of weeks.
  final String? coverImage;

  /// Invite to the course's Discord server, for the whole course: on one
  /// week only (the first), see [discordUrlOf].
  final String? discordUrl;

  /// Idées reçues of the week: each day the user picks one not answered
  /// yet, so the pool is as big as the week and all get done by its end.
  final List<VeganuaryMyth> myths;
  final List<VeganuaryDay> days;

  const VeganuaryWeek({
    required this.number,
    required this.title,
    this.illustration,
    this.pathIllustrations = const [],
    this.coverImage,
    this.discordUrl,
    required this.myths,
    required this.days,
  });

  factory VeganuaryWeek.fromJson(Map<String, dynamic> json) {
    return VeganuaryWeek(
      number: json['number'] as int,
      title: json['title'] as String,
      illustration: json['illustration'] as String?,
      pathIllustrations:
          List<String>.from(json['path_illustrations'] as List? ?? const []),
      coverImage: json['cover_image'] as String?,
      discordUrl: json['discord_url'] as String?,
      myths: [
        for (final myth in json['myths'] as List? ?? const [])
          VeganuaryMyth.fromJson(myth as Map<String, dynamic>),
      ],
      days: [
        for (final day in json['days'] as List)
          VeganuaryDay.fromJson(day as Map<String, dynamic>),
      ],
    );
  }

  /// From the API, maybe written for a later version of the app: what this
  /// one doesn't know is left out (a new block type...).
  factory VeganuaryWeek.fromRemoteJson(Map<String, dynamic> json) {
    _skipUnknown = true;
    try {
      return VeganuaryWeek.fromJson(json);
    } finally {
      _skipUnknown = false;
    }
  }

  /// The invite to the course's Discord server; null when no week has one
  /// (what leads to it is then hidden).
  static Uri? discordUrlOf(List<VeganuaryWeek> weeks) {
    for (final week in weeks) {
      final url = Uri.tryParse(week.discordUrl ?? '');
      if (url != null && url.isScheme('https')) return url;
    }
    return null;
  }

  VeganuaryMyth? mythById(String id) {
    for (final myth in myths) {
      if (myth.id == id) return myth;
    }
    return null;
  }
}

/// Icon of a day's node on the path, after the day's theme (`"icon":
/// "cart"`); add one here and in the node for a new theme.
enum VeganuaryDayIcon {
  info,
  myth,
  recipe,
  supplement,
  book,
  cart,
  cow,
  egg,
  honey,
  plate,
  label,
  outside,
  people,
  travel,
  support,
  sport,
  zoo,
  clothing,
  tourism,
  ecology,
  cosmetics,
  farming,
  pets,
  media,
  shelter,
  dove,
  family,

  /// What the 321 Vegan app can do.
  app,

  /// The last day: the finish line.
  finish
}

class VeganuaryDay {
  /// Number in the whole course (1 to 31), not in the week.
  final int number;
  final VeganuaryDayIcon icon;
  final List<VeganuaryStep> steps;

  /// Last page
  final List<VeganuaryRecapCard> recap;

  const VeganuaryDay({
    required this.number,
    required this.icon,
    required this.steps,
    this.recap = const [],
  });

  factory VeganuaryDay.fromJson(Map<String, dynamic> json) {
    final steps =
        _parseEach(json['steps'] as List, VeganuaryStep.fromJson);
    final iconName = json['icon'] as String?;
    return VeganuaryDay(
      number: json['number'] as int,
      icon: VeganuaryDayIcon.values
              .where((icon) => icon.name == iconName)
              .firstOrNull ??
          VeganuaryDayIcon.info,
      steps: steps,
      recap: [
        for (final card in json['recap'] as List? ?? const [])
          VeganuaryRecapCard.fromJson(card as Map<String, dynamic>),
      ],
    );
  }
}

/// `{"emoji": "🍯", "title": ..., "bullets": [...]}`; `image` (asset path
/// or URL) instead of `emoji` for an illustration.
class VeganuaryRecapCard {
  final String? emoji;
  final String? image;
  final String title;
  final List<String> bullets;

  const VeganuaryRecapCard({
    this.emoji,
    this.image,
    required this.title,
    required this.bullets,
  });

  factory VeganuaryRecapCard.fromJson(Map<String, dynamic> json) {
    return VeganuaryRecapCard(
      emoji: json['emoji'] as String?,
      image: json['image'] as String?,
      title: json['title'] as String,
      bullets: List<String>.from(json['bullets'] as List? ?? const []),
    );
  }
}

/// One page of a day.
sealed class VeganuaryStep {
  const VeganuaryStep();

  factory VeganuaryStep.fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'info':
        return InfoStep(VeganuaryInfo.fromJson(json));
      case 'myth':
        return MythStep(title: json['title'] as String?);
      case 'recipe':
        return RecipeStep.fromJson(json);
      case 'quiz':
        return QuizStep.fromJson(json);
    }
    throw UnknownVeganuaryContent(
        'Unknown Veganuary step type: ${json['type']}');
  }
}

/// `{"type": "quiz", "question": ..., "choices": [{"text": ...,
/// "result": "right"}, {"text": ..., "result": "partial"}, {"text": ...}],
/// "explanation": ...}`: one question, answered once. Put before the info
/// pages it leads to.
class QuizStep extends VeganuaryStep {
  final String question;
  final List<QuizChoice> choices;

  /// Shown once answered, whatever the answer; `**text**` is bold.
  final String explanation;

  const QuizStep({
    required this.question,
    required this.choices,
    required this.explanation,
  });

  factory QuizStep.fromJson(Map<String, dynamic> json) {
    return QuizStep(
      question: json['question'] as String,
      choices: [
        for (final choice in json['choices'] as List)
          QuizChoice.fromJson(choice as Map<String, dynamic>),
      ],
      explanation: json['explanation'] as String,
    );
  }
}

/// `"result"`: "right", "partial" (half right) or "wrong" (when absent).
enum QuizResult { right, partial, wrong }

class QuizChoice {
  final String text;
  final QuizResult result;

  const QuizChoice({required this.text, required this.result});

  factory QuizChoice.fromJson(Map<String, dynamic> json) {
    final result = json['result'] as String? ?? 'wrong';
    return QuizChoice(
      text: json['text'] as String,
      result: QuizResult.values.firstWhere(
        (value) => value.name == result,
        orElse: () =>
            throw UnknownVeganuaryContent(
                'Unknown Veganuary quiz result: $result'),
      ),
    );
  }
}

/// `{"type": "info", "title": ..., "blocks": [...]}`
class InfoStep extends VeganuaryStep {
  final VeganuaryInfo info;

  const InfoStep(this.info);
}

/// `{"type": "myth"}`: the user picks an idée reçue of the week's pool,
/// then reads its answer (two pages).
class MythStep extends VeganuaryStep {
  /// Question above the choices; a default one when null.
  final String? title;

  const MythStep({this.title});
}

/// `{"type": "recipe", "title": ..., "image": ..., "servings": 2,
/// "ingredients": [...], "steps": [...]}`. `servings` can be a number of
/// people or a text ("une tarte"); `ingredients`, plain lines, or groups
/// `{"title": "Pour la pâte", "items": [...]}` (both can be mixed);
/// `credit`, see [RecipeCredit].
class RecipeStep extends VeganuaryStep {
  final String title;

  /// Asset path or URL.
  final String? image;

  /// After "Ingrédients pour" ("2 personnes", "une tarte"), if given.
  final String? servings;
  final List<RecipeIngredients> ingredients;
  final List<String> steps;

  /// The author, when the recipe comes from someone else.
  final RecipeCredit? credit;

  /// Name of its downloaded image, after its title
  /// ("recette-tarte-aux-poireaux"): each recipe saved under its own name.
  String get fileName {
    final slug = slugify(title);
    return slug.isEmpty ? 'recette' : 'recette-$slug';
  }

  const RecipeStep({
    required this.title,
    this.image,
    this.servings,
    required this.ingredients,
    required this.steps,
    this.credit,
  });

  factory RecipeStep.fromJson(Map<String, dynamic> json) {
    final servings = json['servings'];
    // Lines in a row make a group without a title
    final ingredients = <RecipeIngredients>[];
    var lines = <String>[];
    void addLines() {
      if (lines.isEmpty) return;
      ingredients.add(RecipeIngredients(items: lines));
      lines = [];
    }

    for (final entry in json['ingredients'] as List) {
      if (entry is String) {
        lines.add(entry);
      } else {
        addLines();
        ingredients
            .add(RecipeIngredients.fromJson(entry as Map<String, dynamic>));
      }
    }
    addLines();
    return RecipeStep(
      title: json['title'] as String,
      image: json['image'] as String?,
      servings: switch (servings) {
        int people => '$people personne${people > 1 ? 's' : ''}',
        String text => text,
        _ => null,
      },
      ingredients: ingredients,
      steps: List<String>.from(json['steps'] as List),
      credit: json['credit'] == null
          ? null
          : RecipeCredit.fromJson(json['credit'] as Map<String, dynamic>),
    );
  }
}

/// `"credit": {"name": "Aude · The Greenquest", "image": ..., "blog":
/// "https://…", "instagram": "https://www.instagram.com/…/"}`: who a recipe
/// comes from (used with their permission), credited under its title with
/// their portrait and links to their blog and Instagram.
class RecipeCredit {
  final String name;

  /// Asset path or URL of their portrait, shown round.
  final String? image;
  final String? blog;
  final String? instagram;

  const RecipeCredit({
    required this.name,
    this.image,
    this.blog,
    this.instagram,
  });

  factory RecipeCredit.fromJson(Map<String, dynamic> json) {
    return RecipeCredit(
      name: json['name'] as String,
      image: json['image'] as String?,
      blog: json['blog'] as String?,
      instagram: json['instagram'] as String?,
    );
  }

  /// The blog's site, written out ("thegreenquest.org") so it stays
  /// readable in the downloaded image.
  String? get blogLabel => blog == null ? null : linkLabel(blog!);

  /// "@the_greenquest", likewise.
  String? get instagramLabel =>
      instagram == null ? null : linkLabel(instagram!);
}

/// A link written out, to be read as well as tapped: "@the_greenquest" for
/// an Instagram account, the site otherwise ("thegreenquest.org").
String linkLabel(String url) {
  final uri = Uri.parse(url);
  final host = uri.host.replaceFirst('www.', '');
  if (host != 'instagram.com') return host;
  final account = uri.pathSegments
      .firstWhere((segment) => segment.isNotEmpty, orElse: () => '');
  return account.isEmpty ? 'Instagram' : '@$account';
}

class RecipeIngredients {
  /// "Pour la pâte"; null for lines given without a group.
  final String? title;
  final List<String> items;

  const RecipeIngredients({this.title, required this.items});

  factory RecipeIngredients.fromJson(Map<String, dynamic> json) {
    return RecipeIngredients(
      title: json['title'] as String?,
      items: List<String>.from(json['items'] as List),
    );
  }
}

/// An info page (or a myth's answer): a title, then blocks shown one under
/// the other, see [VeganuaryBlock.fromJson], then its sources, if any.
class VeganuaryInfo {
  final String title;

  /// `"image"`: above the title (asset path or URL), e.g. the animal the
  /// page is about.
  final String? image;
  final List<VeganuaryBlock> blocks;

  /// Listed under the blocks, numbered from 1: `[1]` in a text or bullet
  /// refers to the first one.
  final List<VeganuarySource> sources;

  const VeganuaryInfo({
    required this.title,
    this.image,
    required this.blocks,
    this.sources = const [],
  });

  /// Grid cards with details: all to open before going on.
  Iterable<GridItem> get cardsToOpen => blocks
      .whereType<GridBlock>()
      .expand((grid) => grid.items)
      .where((item) => item.details != null);

  factory VeganuaryInfo.fromJson(Map<String, dynamic> json) {
    return VeganuaryInfo(
      title: json['title'] as String,
      image: json['image'] as String?,
      blocks: _parseEach(
          json['blocks'] as List? ?? const [], VeganuaryBlock.fromJson),
      sources: [
        for (final source in json['sources'] as List? ?? const [])
          VeganuarySource.fromJson(source as Map<String, dynamic>),
      ],
    );
  }
}

/// `{"label": "Reed et al., Reproductive Toxicology, 2021", "url": ...}`
class VeganuarySource {
  final String label;
  final String url;

  const VeganuarySource({required this.label, required this.url});

  factory VeganuarySource.fromJson(Map<String, dynamic> json) {
    return VeganuarySource(
      label: json['label'] as String,
      url: json['url'] as String,
    );
  }
}

/// A piece of an info page. In text and bullets, `**text**` is bold.
sealed class VeganuaryBlock {
  const VeganuaryBlock();

  factory VeganuaryBlock.fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'text':
        return TextBlock(json['text'] as String);
      case 'bullets':
        return BulletsBlock(List<String>.from(json['items'] as List));
      case 'image':
        return ImageBlock(
          src: json['src'] as String,
          caption: json['caption'] as String?,
        );
      case 'callout':
        return CalloutBlock(json['text'] as String);
      case 'app_link':
        final target = json['target'] as String;
        return AppLinkBlock(
          label: json['label'] as String,
          text: json['text'] as String?,
          target: AppLinkTarget.values.firstWhere(
            (value) => value.json == target,
            orElse: () => throw UnknownVeganuaryContent(
                'Unknown Veganuary link target: $target'),
          ),
        );
      case 'grid':
        return GridBlock(
          // At least one (laid out row after row, `columns` at a time)
          columns: (json['columns'] as int? ?? 2).clamp(1, 4),
          items: [
            for (final item in json['items'] as List)
              GridItem.fromJson(item as Map<String, dynamic>),
          ],
        );
    }
    throw UnknownVeganuaryContent(
        'Unknown Veganuary block type: ${json['type']}');
  }
}

/// `{"type": "text", "text": ...}`: a paragraph.
class TextBlock extends VeganuaryBlock {
  final String text;

  const TextBlock(this.text);
}

/// `{"type": "bullets", "items": [...]}`
class BulletsBlock extends VeganuaryBlock {
  final List<String> items;

  const BulletsBlock(this.items);
}

/// `{"type": "image", "src": ..., "caption": ...}`: [src] is an asset path
/// or a URL.
class ImageBlock extends VeganuaryBlock {
  final String src;
  final String? caption;

  const ImageBlock({required this.src, this.caption});
}

/// `{"type": "callout", "text": ...}`: a highlighted box (tip, source...),
/// plain text.
class CalloutBlock extends VeganuaryBlock {
  final String text;

  const CalloutBlock(this.text);
}

/// `{"type": "app_link", "label": "Tout savoir sur la B12", "target":
/// "b12_info"}`: a button opening a page of the app.
class AppLinkBlock extends VeganuaryBlock {
  final String label;

  /// `"text": "Scannez le code-barres…"`: under the label, smaller,
  /// instead of the target's own (plain text: no bold).
  final String? text;
  final AppLinkTarget target;

  const AppLinkBlock({required this.label, this.text, required this.target});
}

/// Pages of the app a link can open; add one here (and where the link
/// opens it, in the step views) for a new one.
enum AppLinkTarget {
  /// The B12 explanations ("Plus d'informations").
  b12Info('b12_info'),

  /// The B12 reminder settings.
  b12Reminder('b12_reminder'),

  /// The map tab on the places, leaving the day (it resumes where it was
  /// left).
  restaurantsMap('restaurants_map'),

  /// The map tab on the shops where products were found, likewise.
  productsMap('products_map'),

  /// The partner shops and their promo codes ("Boutiques solidaires").
  partners('partners'),

  /// The Scan tab, leaving the day like the maps.
  scanner('scanner'),

  /// The product search on "Cosmétique", over the day; a barcode picked
  /// there leaves the day for the Scan tab.
  searchCosmetics('search_cosmetics'),

  /// The product search on "Additif", likewise.
  searchAdditives('search_additives'),

  /// The Vegandex page, over the day.
  vegandex('vegandex'),

  /// A PDF of the answers to all the idées reçues of the course.
  downloadAnswers('download_answers'),

  /// The recipes unlocked, as images.
  downloadRecipes('download_recipes');

  /// Its name in the JSON.
  final String json;

  const AppLinkTarget(this.json);
}

/// `{"type": "grid", "columns": 2, "items": [{"image": ..., "label":
/// "Conserves", "text": "Pois chiches, lentilles…"}]}`: cards side by side
/// (2 columns when absent), e.g. what to have in the cupboard. With 1
/// column, a list: each image beside its text, for longer texts.
class GridBlock extends VeganuaryBlock {
  final int columns;
  final List<GridItem> items;

  const GridBlock({required this.columns, required this.items});
}

class GridItem {
  /// Asset path or URL; none: just the label and text.
  final String? image;

  /// `"cover": true`: [image] is a book cover, shown upright (2:3) rather
  /// than in a square.
  final bool cover;

  /// `"emoji": "🥪"`: shown instead of an image.
  final String? emoji;

  /// `"icon": "book"` (or "podcast", "instagram", "site"): a plain tile
  /// with that icon instead of an image, for a card without one (a book, an
  /// account without a logo).
  final String? icon;
  final String label;

  /// Under the label, smaller; `**text**` is bold.
  final String? text;

  /// `"details": {"title": ..., "blocks": [...], "sources": [...]}`: the
  /// card opens them in a bottom sheet (the title defaults to the label), and is
  /// checked once they were read.
  final VeganuaryInfo? details;

  /// `"button": "Fermer"` in the details: the label of the button closing
  /// them, when « J'ai compris » makes no sense (e.g. a testimonial).
  final String? detailsButton;

  /// `"links": ["https://www.instagram.com/…/", {"label": "Écouter", "url":
  /// "https://linktr.ee/…"}]`: under the text, a chip per link, to go
  /// follow an account or visit a site. Optional to open, unlike [details].
  final List<GridLink> links;

  const GridItem({
    this.image,
    this.cover = false,
    this.emoji,
    this.icon,
    required this.label,
    this.text,
    this.details,
    this.detailsButton,
    this.links = const [],
  });

  factory GridItem.fromJson(Map<String, dynamic> json) {
    final label = json['label'] as String;
    final details = json['details'] as Map<String, dynamic>?;
    return GridItem(
      image: json['image'] as String?,
      cover: json['cover'] as bool? ?? false,
      emoji: json['emoji'] as String?,
      icon: json['icon'] as String?,
      label: label,
      text: json['text'] as String?,
      details: details == null
          ? null
          : VeganuaryInfo.fromJson({'title': label, ...details}),
      detailsButton: details?['button'] as String?,
      links: [
        for (final link in json['links'] as List? ?? const [])
          GridLink.fromJson(link as Object),
      ],
    );
  }
}

/// A grid card's link: just its URL, written out on the chip (see
/// [linkLabel]), or `{"label": "Écouter", "url": ...}` when the address says
/// nothing (a linktree, a podcast page).
class GridLink {
  final String url;
  final String label;

  const GridLink({required this.url, required this.label});

  factory GridLink.fromJson(Object json) {
    if (json is String) return GridLink(url: json, label: linkLabel(json));
    final map = json as Map<String, dynamic>;
    final url = map['url'] as String;
    return GridLink(url: url, label: map['label'] as String? ?? linkLabel(url));
  }
}

/// `{"id": ..., "label": ..., "answer": {"title": ..., "blocks": [...]},
/// "recap": {...}}`
class VeganuaryMyth {
  /// Saved in the progress: never change it once released.
  final String id;

  /// What the user picks from ("Les végans sont carencés").
  final String label;
  final VeganuaryInfo answer;

  /// Added to the recap of the day it's picked.
  final VeganuaryRecapCard? recap;

  const VeganuaryMyth({
    required this.id,
    required this.label,
    required this.answer,
    this.recap,
  });

  factory VeganuaryMyth.fromJson(Map<String, dynamic> json) {
    final recap = json['recap'] as Map<String, dynamic>?;
    return VeganuaryMyth(
      id: json['id'] as String,
      label: json['label'] as String,
      answer: VeganuaryInfo.fromJson(json['answer'] as Map<String, dynamic>),
      recap: recap == null ? null : VeganuaryRecapCard.fromJson(recap),
    );
  }
}

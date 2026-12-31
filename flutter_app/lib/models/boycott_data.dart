import 'package:vegan_app/l10n/content_texts.dart';

class BoycottBrand {
  final String match;
  final String display;
  final List<String> aliases;

  const BoycottBrand(this.match, this.display, {this.aliases = const []});
}

/// [id]: its text is `brand.<id>` in lib/assets/content, whose "[1]" are the
/// [sources], in order.
class BoycottGroup {
  final String id;
  final String name;
  final List<String> sources;
  final List<BoycottBrand> brands;

  const BoycottGroup({
    required this.id,
    required this.name,
    this.sources = const [],
    required this.brands,
  });
}

/// A brand on its own; [id] as in [BoycottGroup].
class BoycottOther {
  final String id;
  final String match;
  final String display;
  final List<String> sources;
  final List<String> aliases;

  const BoycottOther({
    required this.id,
    required this.match,
    required this.display,
    this.sources = const [],
    this.aliases = const [],
  });
}

class BoycottMatch {
  final String id;
  final String brandDisplay;
  final String? groupName;
  final List<String> sources;

  const BoycottMatch({
    required this.id,
    required this.brandDisplay,
    this.groupName,
    this.sources = const [],
  });

  /// In the app's language.
  String get reason => ContentTexts.find('brand.$id') ?? '';
}

class BoycottData {
  static const List<BoycottGroup> groups = [
    BoycottGroup(
      id: 'mars',
      name: 'Mars Group',
      sources: [
        'https://brandaudit.breakfreefromplastic.org/brand-audit-2023/',
        'https://www.business-humanrights.org/en/latest-news/nestle-mars-among-firms-named-in-cocoa-child-labour-suit/',
        'https://eu.usatoday.com/story/money/2023/12/01/mars-child-labor-cbs-investigation-findings-response/71769249007/',
        'https://www.business-humanrights.org/en/latest-news/us-co-mars-leases-40000-sqm-warehouse-in-russia-despite-pledges-to-halt-investments/',
      ],
      brands: [
        BoycottBrand('mars', 'Mars'),
        BoycottBrand('dove', 'Dove'),
        BoycottBrand('bounty', 'Bounty'),
        BoycottBrand('ben\'s original', 'Ben\'s Original'),
        BoycottBrand('ben\'s', 'Ben\'s'),
        BoycottBrand('skittles', 'Skittles'),
        BoycottBrand('m&m\'s', 'M&M\'s'),
        BoycottBrand('snickers', 'Snickers'),
        BoycottBrand('twix', 'Twix'),
        BoycottBrand('milky way', 'Milky Way', aliases: ['milkyway']),
        BoycottBrand('maltesers', 'Maltesers'),
        BoycottBrand('starburst', 'Starburst'),
        BoycottBrand('extra', 'Extra'),
        BoycottBrand('orbit', 'Orbit'),
        BoycottBrand('wrigley\'s', 'Wrigley\'s', aliases: ['wrigleys']),
        BoycottBrand('ebly', 'Ebly'),
        BoycottBrand('suzi wan', 'Suzi Wan'),
      ],
    ),
    BoycottGroup(
      id: 'carrefour',
      name: 'Carrefour Group',
      sources: [
        'https://web.archive.org/web/20200428183820/https://www.theguardian.com/global-development/2014/jun/10/supermarket-prawns-thailand-produced-slave-labour',
        'https://www.lefigaro.fr/flash-eco/deforestation-en-amazonie-carrefour-interpelle-sur-ses-fournisseurs-20220905',
        'https://web.archive.org/web/20090829214838/http://portal.prefeitura.sp.gov.br/noticias/coordenadorias/diversidade_sexual/2008/09/0006',
        'https://bdsmovement.net/boycott-carrefour',
      ],
      brands: [
        BoycottBrand('carrefour', 'Carrefour'),
        BoycottBrand('carrefour bio', 'Carrefour'),
        BoycottBrand('reflets de france', 'Reflets de France'),
        BoycottBrand('tex', 'Tex'),
        BoycottBrand('grand jury', 'Grand Jury'),
      ],
    ),
    BoycottGroup(
      id: 'coca_cola',
      name: 'Coca-Cola Company',
      sources: [
        'https://www.forbes.com/sites/trevornace/2019/10/29/coca-cola-named-the-worlds-most-polluting-brand-in-plastic-waste-audit/',
        'https://www.indiatimes.com/news/india/pepsico-was-the-biggest-plastic-polluter-in-india-in-2022-coca-cola-globally-584817.html',
        'https://waronwant.org/news-analysis/coca-cola-drinking-world-dry',
        'https://www.bdsfrance.org/coca-cola-etancher-la-soif-des-soldats-genocidaires-disrael/',
      ],
      brands: [
        BoycottBrand('coca-cola', 'Coca-Cola', aliases: ['coca cola']),
        BoycottBrand('fanta', 'Fanta'),
        BoycottBrand('sprite', 'Sprite'),
        BoycottBrand('tropico', 'Tropico'),
        BoycottBrand('minute maid', 'Minute Maid'),
        BoycottBrand('powerade', 'Powerade'),
        BoycottBrand('monster', 'Monster'),
        BoycottBrand('fuze tea', 'Fuze Tea', aliases: ['fuzetea']),
        BoycottBrand('innocent', 'Innocent'),
        BoycottBrand('vitaminwater', 'Vitaminwater'),
      ],
    ),
    BoycottGroup(
      id: 'pepsico',
      name: 'PepsiCo',
      sources: [
        'https://www.fastcompany.com/90425011/coca-cola-nestle-and-pepsico-are-the-worlds-biggest-plastic-polluters-again',
        'https://www.theguardian.com/environment/2017/jul/21/pepsico-unilever-and-nestle-accused-of-complicity-in-illegal-rainforest-destruction',
        'https://fr-cjpme.nationbuilder.com/fs_239'
      ],
      brands: [
        BoycottBrand('pepsico', 'PepsiCo'),
        BoycottBrand('pepsi', 'Pepsi'),
        BoycottBrand('sabra', 'Sabra'),
        BoycottBrand('lay\'s', 'Lay\'s', aliases: ['lays']),
        BoycottBrand('quaker', 'Quaker'),
        BoycottBrand('doritos', 'Doritos'),
        BoycottBrand('cheetos', 'Cheetos'),
        BoycottBrand('tostitos', 'Tostitos'),
        BoycottBrand('bénénuts', 'Bénénuts', aliases: ['benenuts']),
        BoycottBrand('rockstar', 'Rockstar'),
        BoycottBrand('mountain dew', 'Mountain Dew', aliases: ['montain dew']),
        BoycottBrand('gatorade', 'Gatorade'),
        BoycottBrand('mirinda', 'Mirinda'),
        BoycottBrand('7up', '7UP'),
        BoycottBrand('tropicana', 'Tropicana'),
        BoycottBrand('lipton', 'Lipton'),
        BoycottBrand('sodastream', 'Sodastream'),
      ],
    ),
    BoycottGroup(
      id: 'nestle',
      name: 'Nestlé',
      sources: [
        'https://web.archive.org/web/20081226141935/http://news.bbc.co.uk/1/hi/world/africa/1272522.stm',
        'https://web.archive.org/web/20090114115945/http://news.bbc.co.uk/2/hi/africa/1311982.stm',
        'https://web.archive.org/web/20170629043128/http://www.thenational.ae/arts-culture/the-human-rights-and-wrongs-of-nestl-and-water-for-all',
        'https://www.lemonde.fr/planete/article/2026/03/26/nestle-poursuivi-pour-decharges-sauvages-pres-de-vittel-750-000-euros-d-amende-requis-et-remise-en-etat-exigee_6674415_3244.html'
      ],
      brands: [
        BoycottBrand('nestlé', 'Nestlé', aliases: ['nestle']),
        BoycottBrand('garden gourmet', 'Garden Gourmet'),
        BoycottBrand('maggi', 'Maggi'),
        BoycottBrand('nescafé', 'Nescafé', aliases: ['nescafe']),
        BoycottBrand('nespresso', 'Nespresso'),
        BoycottBrand('nesquik', 'Nesquik', aliases: ['nesquick']),
        BoycottBrand('kit kat', 'Kit Kat', aliases: ['kitkat']),
        BoycottBrand('perrier', 'Perrier'),
        BoycottBrand('vittel', 'Vittel', aliases: ['vitel']),
        BoycottBrand('san pellegrino', 'San Pellegrino'),
      ],
    ),
    BoycottGroup(
      id: 'unilever',
      name: 'Unilever',
      sources: [
        'https://www.aljazeera.com/news/2022/6/30/unilever-sells-benjerrys-ice-cream-to-local-licensee-in-israel',
        'https://www.reuters.com/investigates/special-report/global-plastic-unilever/',
        'https://web.archive.org/web/20180423210624/https://www.amnesty.org/en/documents/asa21/5184/2016/en/',
      ],
      brands: [
        BoycottBrand('marmite', 'Marmite'),
        BoycottBrand('unilever', 'Unilever'),
        BoycottBrand('knorr', 'Knorr'),
        BoycottBrand('maïzena', 'Maïzena', aliases: ['maizena']),
        BoycottBrand('maille', 'Maille'),
        BoycottBrand('amora', 'Amora'),
        BoycottBrand('hellmann\'s', 'Hellmann\'s', aliases: ['hellmanns']),
        BoycottBrand('ben & jerry\'s', 'Ben & Jerry\'s',
            aliases: ['ben & jerrys', 'ben&jerry\'s']),
        BoycottBrand('éléphant', 'Éléphant',
            aliases: ['elephant', 'eléphant']),
        BoycottBrand('the vegetarian butcher', 'The Vegetarian Butcher'),
      ],
    ),
    BoycottGroup(
      id: 'loreal',
      name: 'L\'Oréal',
      sources: [
        'https://brusselsmorning.com/does-loreal-support-israel-business-activities-boycotts/75552/',
        'https://www.bbc.com/news/world-middle-east-68172560',
        'https://www.crueltyfreekitty.com/brands/loreal/'
      ],
      brands: [
        BoycottBrand('l\'oréal', 'L\'Oréal',
            aliases: ['l\'oreal', 'loréal', 'loreal']),
        BoycottBrand('garnier', 'Garnier'),
        BoycottBrand('maybelline', 'Maybelline'),
        BoycottBrand('nyx', 'NYX'),
        BoycottBrand('lancôme', 'Lancôme', aliases: ['lancome']),
        BoycottBrand('la roche-posay', 'La Roche-Posay',
            aliases: ['la roche posay', 'laroche-posay']),
        BoycottBrand('cerave', 'CeraVe'),
        BoycottBrand('vichy', 'Vichy'),
        BoycottBrand('kérastase', 'Kérastase', aliases: ['kerastase']),
        BoycottBrand('redken', 'Redken'),
        BoycottBrand('kiehl\'s', 'Kiehl\'s', aliases: ['kiehls']),
      ],
    ),
    BoycottGroup(
      id: 'lidl',
      name: 'Lidl',
      sources: [
        'https://www.theguardian.com/world/2008/mar/27/germany.supermarkets',
        'https://www.mashed.com/94133/untold-truth-lidl/',
        'https://www.l214.com/stop-cruaute/lidl/',
        'https://www.webdo.tn/fr/actualite/international/scandale-en-france-des-produits-israeliens-avec-de-faux-etiquetages-pour-contourner-le-boycott/210184/'
      ],
      brands: [
        BoycottBrand('lidl', 'Lidl'),
        BoycottBrand('snack day', 'Snack Day'),
        BoycottBrand('freshona', 'Freshona'),
        BoycottBrand('favorina', 'Favorina'),
        BoycottBrand('deluxe', 'Deluxe'),
        BoycottBrand('cien', 'Cien'),
        BoycottBrand('solevita', 'Solevita'),
        BoycottBrand('sondey', 'Sondey'),
        BoycottBrand('vemondo', 'Vemondo'),
        BoycottBrand('crownfield', 'Crownfield'),
      ],
    ),
    BoycottGroup(
      id: 'mondelez',
      name: 'Mondelez',
      sources: [
        'https://www.independent.co.uk/environment/orangutans-palm-oil-habitat-rainforest-cadbury-mondelez-oreos-indonesia-greenpeace-a8630801.html',
        'https://www.theguardian.com/law/2022/apr/03/cadbury-faces-fresh-accusations-of-child-labour-on-cocoa-farms-in-ghana',
        'https://bdscoalition.ca/2025/03/14/mondelez-international-supporter-of-apartheid/',
      ],
      brands: [
        BoycottBrand('mondelez', 'Mondelez'),
        BoycottBrand('oreo', 'Oreo'),
        BoycottBrand('milka', 'Milka'),
        BoycottBrand('toblerone', 'Toblerone'),
        BoycottBrand('cadbury', 'Cadbury'),
        BoycottBrand('belvita', 'BelVita'),
        BoycottBrand('côte d\'or', 'Côte d\'Or', aliases: ['cote d\'or']),
        BoycottBrand('lu', 'LU'),
        BoycottBrand('prince', 'Prince'),
        BoycottBrand('mikado', 'Mikado'),
        BoycottBrand('belin', 'Belin'),
        BoycottBrand('heudebert', 'Heudebert'),
        BoycottBrand('sour patch', 'Sour Patch'),
      ],
    ),
    BoycottGroup(
      id: 'danone',
      name: 'Danone',
      sources: [
        'https://web.archive.org/web/20201112021537/http://www.independent.co.uk/news/uk/home-news/after-nestle-aptamil-manufacturer-danone-now-hit-breast-milk-scandal-8679226.html',
        'https://web.archive.org/web/20160502150942/http://www.theguardian.com/world/2013/feb/15/babies-health-formula-indonesia-breastfeeding',
        'https://www.euronews.com/2023/06/15/french-region-on-the-brink-of-desertification-says-hydrobiologist',
        'https://www.theguardian.com/environment/2023/jan/10/activists-sue-french-food-firm-danone-plastics-footprint',
      ],
      brands: [
        BoycottBrand('danone', 'Danone'),
        BoycottBrand('alpro', 'Alpro'),
        BoycottBrand('volvic', 'Volvic'),
        BoycottBrand('evian', 'Evian'),
        BoycottBrand('bledina', 'Blédina'),
      ],
    ),
    BoycottGroup(
      id: 'ferrero',
      name: 'Ferrero',
      sources: [
        'https://www.washingtonpost.com/graphics/2019/business/ferrero-chocolate-cocoa-child-labor/',
      ],
      brands: [
        BoycottBrand('ferrero', 'Ferrero'),
        BoycottBrand('nutella', 'Nutella'),
        BoycottBrand('kinder', 'Kinder'),
        BoycottBrand('tic tac', 'Tic Tac', aliases: ['tictac']),
        BoycottBrand('raffaello', 'Raffaello'),
        BoycottBrand('mon chéri', 'Mon Chéri', aliases: ['mon cheri']),
        BoycottBrand('bueno', 'Bueno'),
      ],
    ),
    BoycottGroup(
      id: 'decathlon',
      name: 'Decathlon Group',
      sources: [
        'https://www.placegrenet.fr/2025/08/12/vente-de-poissons-vivants-pour-la-peche-au-vif-lassociation-paz-porte-plainte-contre-trois-decathlon-iserois/657646',
        'https://www.nosviventia.com/tribune-decathlon-2026/',
        'https://www.nosviventia.com/stop-chasse-decathlon/',
        'https://disclose.ngo/fr/article/travail-force-en-chine-decathlon-reconnait-ses-defaillances-en-toute-discretion',
      ],
      brands: [
        BoycottBrand('decathlon', 'Decathlon'),
      ],
    ),
  ];

  static const List<BoycottOther> others = [
    BoycottOther(
      id: 'starbucks',
      match: 'starbucks',
      display: 'Starbucks',
      sources: [
        'https://web.archive.org/web/20160210024015/http://uk.reuters.com/article/us-britain-starbucks-tax-idUKBRE89E0EX20121015',
        'https://web.archive.org/web/20191221001509/https://www.oxfamamerica.org/press/starbucks-opposes-ethiopia-coffee-trademark-plan/',
        'https://web.archive.org/web/20220215175957/https://www.theguardian.com/business/2021/nov/23/starbucks-aggressive-anti-union-effort-new-york-stores-organize',
      ],
    ),
    BoycottOther(
      id: 'osem',
      match: 'osem',
      display: 'Osem',
    ),
    BoycottOther(
      id: 'ahava',
      match: 'ahava',
      display: 'Ahava',
    ),
    BoycottOther(
      id: 'oatly',
      match: 'oatly',
      display: 'Oatly',
      sources:[
      'https://www.retaildetail.be/fr/news/food/le-lait-davoine-oatly-menace-de-boycott/'
      ]
    ),
    BoycottOther(
      id: 'redefine_meat',
      match: 'redefine meat',
      display: 'Redefine Meat',
    ),
    BoycottOther(
      id: 'henaff',
      match: 'hénaff',
      display: 'Hénaff',
      aliases: ['henaff'],
    ),
    BoycottOther(
      id: 'red_bull',
      match: 'red bull',
      display: 'Red Bull',
      aliases: ['redbull'],
    ),
    BoycottOther(
      id: 'maayane',
      match: 'maayane',
      display: 'Maayane',
    ),
  ];

  static BoycottMatch? findBrand(String brandInput) {
    final brandList =
        brandInput.split(',').map((e) => e.trim().toLowerCase()).toList();

    for (final brand in brandList) {
      for (final group in groups) {
        for (final b in group.brands) {
          if (b.match == brand || b.aliases.contains(brand)) {
            return BoycottMatch(
              id: group.id,
              brandDisplay: b.display,
              groupName: group.name,
              sources: group.sources,
            );
          }
        }
      }
      for (final other in others) {
        if (other.match == brand || other.aliases.contains(brand)) {
          return BoycottMatch(
            id: other.id,
            brandDisplay: other.display,
            groupName: null,
            sources: other.sources,
          );
        }
      }
    }
    return null;
  }
}

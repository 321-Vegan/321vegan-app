import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../helpers/external_links.dart';
import '../../services/veganuary_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_button.dart';
import '../shared/bottom_sheet_shell.dart';
import '../shared/page_dots_indicator.dart';

const String veganuaryDisclaimer =
    'Les informations partagées dans ce parcours ne remplacent pas un avis '
    'médical ni le suivi par un·e diététicien·ne.';

const String veganuaryDisclaimerDetails =
    "Un accompagnement peut être utile pour tout changement d'alimentation, "
    "particulièrement pendant la grossesse et l'allaitement, pour les "
    'enfants, ou si vous avez un problème de santé. La nutrition végétale '
    "n'est pas toujours bien enseignée, et certain·es professionnel·les de "
    "santé n'ont pas les connaissances les plus récentes sur le sujet. "
    "N'hésitez pas à chercher un·e diététicien·ne formé·e ou habitué·e à "
    "l'alimentation végétale. Et si on vous déconseille ce mode "
    "d'alimentation, vous pouvez tout à fait consulter une autre personne "
    'mieux formée.';

class _Step {
  final String? image;
  final String title;
  final String text;

  /// Smaller, below [text].
  final String? details;

  /// A button to join the Discord server, below [text] (if the content has
  /// its invite).
  final bool discord;

  const _Step({
    this.image,
    required this.title,
    required this.text,
    this.details,
    this.discord = false,
  });
}

const _steps = [
  _Step(
    image: 'lib/assets/images/characters/watermelon.webp',
    title: 'Bienvenue dans le Parcours 321 Vegan !',
    text: '${VeganuaryService.totalDays} jours pour trouver les réponses aux '
        "questions qu'on se pose sur le véganisme : chaque "
        'jour, une info et une idée reçue à démonter, et des recettes !',
  ),
  _Step(
    image: 'lib/assets/images/characters/cow-ok.webp',
    title: 'À votre rythme',
    text: 'Un nouveau jour se débloque chaque jour. Un jour manqué ? Pas de '
        "souci, vous pourrez le rattraper.",
  ),
  _Step(
    image: VeganuaryService.discordLogo,
    title: "Vous n'êtes pas seul·e",
    text: 'Tout au long du parcours, retrouvez-nous sur notre serveur '
        "Discord : posez vos questions, échangez avec d'autres véganes, "
        'partagez vos découvertes.',
    discord: true,
  ),
  // No image: the text is long
  _Step(
    title: 'Avant de commencer',
    text: veganuaryDisclaimer,
    details: veganuaryDisclaimerDetails,
  ),
];

/// First-visit intro sheet of the Veganuary tab, in a few swipeable steps
/// ending with the health disclaimer, shown once: the caller marks it as
/// seen however it's closed ("C'est parti !" or swiped away).
class VeganuaryWelcomeModal extends StatefulWidget {
  const VeganuaryWelcomeModal({super.key});

  @override
  State<VeganuaryWelcomeModal> createState() => _VeganuaryWelcomeModalState();
}

class _VeganuaryWelcomeModalState extends State<VeganuaryWelcomeModal> {
  final _pageController = PageController();
  int _page = 0;

  /// Null until the content is there: still downloading on the first visit.
  Uri? _discordUrl;

  bool get _isLast => _page == _steps.length - 1;

  @override
  void initState() {
    super.initState();
    _loadDiscordUrl();
  }

  Future<void> _loadDiscordUrl() async {
    final url = await VeganuaryService.discordUrl();
    if (mounted && url != null) setState(() => _discordUrl = url);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      Navigator.of(context).pop(true);
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Widget _buildStep(_Step step) {
    final discordUrl = step.discord ? _discordUrl : null;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24.w),
      // Scrolls on small screens (the disclaimer is long)
      child: SingleChildScrollView(
        child: Column(
          children: [
            Text(
              step.title,
              style: AppTextStyles.baloo26,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 48.h),
            if (step.image != null) ...[
              Image.asset(step.image!, height: 380.h),
              SizedBox(height: 48.h),
            ],
            Text(
              step.text,
              textAlign: TextAlign.center,
              style:
                  AppTextStyles.bodyRegular15.copyWith(color: Colors.grey[600]),
            ),
            if (discordUrl != null) ...[
              SizedBox(height: 36.h),
              AppButton(
                label: 'Rejoindre le Discord',
                icon: FontAwesomeIcons.discord,
                compact: true,
                backgroundColor: kAccentYellow,
                onPressed: () => openExternalUrl(context, discordUrl),
              ),
            ],
            if (step.details != null) ...[
              SizedBox(height: 24.h),
              Text(
                step.details!,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyRegular13
                    .copyWith(color: Colors.grey[600]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return BottomSheetShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // As tall as the tallest step (laid out hidden underneath), the
          // shorter ones centered in it; scrolls past 65% of the screen
          ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.65),
            child: SizedBox(
              width: double.infinity,
              child: Stack(
                children: [
                  for (final step in _steps)
                    Visibility(
                      visible: false,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: _buildStep(step),
                    ),
                  Positioned.fill(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _steps.length,
                      onPageChanged: (page) => setState(() => _page = page),
                      itemBuilder: (context, index) =>
                          Center(child: _buildStep(_steps[index])),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 24.h),
          PageDotsIndicator(
            count: _steps.length,
            currentIndex: _page,
            activeColor: primary,
          ),
          SizedBox(height: 48.h),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              label: _isLast ? "C'est parti !" : 'Suivant',
              backgroundColor: primary,
              onPressed: _next,
            ),
          ),
        ],
      ),
    );
  }
}

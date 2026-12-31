/// Centralised asset path constants — keeps `assets/images/...` strings
/// out of page code and makes it obvious where to drop new webp images.
class AppAssets {
  AppAssets._();

  static const String _base = 'assets/images';

  // Home
  static const String greenLensButton = '$_base/home/green_lens_button.webp';

  // Profile
  static const String founderSignature = '$_base/profile/founder_signature.png';

  // Shared
  static const String bluedotSplashLogo = '$_base/shared/bluedot_splash_logo.webp';
  static const String bluedotIcon = '$_base/shared/bluedot_icon.webp';

  // Green Lens Tutorial Reference Photos
  static const String tutorialFullTree = '$_base/tutorials/green_lens/full_tree.webp';
  static const String tutorialLeaves = '$_base/tutorials/green_lens/leaves.webp';
  static const String tutorialTrunkBark = '$_base/tutorials/green_lens/trunk_bark.webp';
  static const String tutorialFlowersFruits = '$_base/tutorials/green_lens/flowers_fruits.webp';
  static const String tutorialAdditionalAngle = '$_base/tutorials/green_lens/additional_angle.webp';
}

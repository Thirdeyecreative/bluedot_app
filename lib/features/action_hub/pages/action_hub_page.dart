import '../widgets/checkout_pan_field.dart';
import '../models/donation_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/cashfree_payment_service.dart';
import '../../../core/services/payment_state_sync.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/media_carousel.dart';
import '../../../core/widgets/skeletons.dart';
import '../../auth/providers/auth_provider.dart';
import '../../home/models/campaign_model.dart';
import '../../home/providers/home_provider.dart';
import '../../profile/pages/settings_page.dart';
import '../data/action_repository.dart';
import '../models/event_model.dart';
import '../providers/action_provider.dart';

class ActionHubPage extends ConsumerStatefulWidget {
  final int initialTab;
  const ActionHubPage({super.key, this.initialTab = 0});

  @override
  ConsumerState<ActionHubPage> createState() => _ActionHubPageState();
}

class _ActionHubPageState extends ConsumerState<ActionHubPage>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(
      initialIndex: widget.initialTab,
      length: 2,
      vsync: this,
    );
  }

  @override
  void didUpdateWidget(covariant ActionHubPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      _tab.animateTo(widget.initialTab);
    }
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final campaignsAsync = ref.watch(campaignsProvider);
    final hasCampaigns = campaignsAsync.maybeWhen(
      data: (list) => list.isNotEmpty,
      orElse: () => false,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.go('/home');
      },
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (_, _) => [
            SliverAppBar(
              floating: true,
              snap: true,
              leadingWidth: 64,
              leading: Padding(
                padding: const EdgeInsets.only(
                  left: 16.0,
                  top: 8.0,
                  bottom: 8.0,
                ),
                child: GestureDetector(
                  onTap: () => context.go('/home'),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primaryYellow,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(20),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppColors.textDark,
                      size: 20,
                    ),
                  ),
                ),
              ),
              title: Text(
                hasCampaigns ? 'Action Hub' : 'Events',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.volunteer_activism_outlined, size: 16),
                    label: const Text('Contribute'),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      useRootNavigator: true,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const DonationSheet.general(),
                    ),
                  ),
                ),
              ],
              bottom: hasCampaigns
                  ? TabBar(
                      controller: _tab,
                      labelColor: AppColors.primaryBlue,
                      unselectedLabelColor: AppColors.slateBlue,
                      indicatorColor: AppColors.primaryBlue,
                      indicatorWeight: 3,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontWeight: FontWeight.w400,
                        fontSize: 14,
                      ),
                      tabs: const [
                        Tab(text: 'Campaigns'),
                        Tab(text: 'Events'),
                      ],
                    )
                  : null,
            ),
          ],
          body: hasCampaigns
              ? TabBarView(
                  controller: _tab,
                  children: [_CampaignsTab(), _DrivesTab()],
                )
              : _DrivesTab(),
        ),
      ),
    );
  }
}

// ── Tab 1: Upcoming Drives ────────────────────────────────────────────────────

class _DrivesTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(eventsProvider);
    return RefreshIndicator.noSpinner(
      onRefresh: () async {
        await Future.wait([
          ref.refresh(eventsProvider.future),
          ref.refresh(homeFeedProvider.future),
          ref.read(authNotifierProvider.notifier).refreshProfile(),
        ]);
      },
      child: events.when(
        skipLoadingOnRefresh: false,
        data: (list) => list.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 100),
                  Center(child: Text('No upcoming drives. Check back soon!')),
                ],
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                itemCount: list.length,
                itemBuilder: (_, i) => _EventDriveCard(event: list[i])
                    .animate()
                    .fadeIn(delay: (80 * i).ms)
                    .slideY(begin: 0.05, end: 0, delay: (80 * i).ms),
              ),
        loading: () => const SingleChildScrollView(
          physics: NeverScrollableScrollPhysics(),
          child: SkeletonContentCards(coverHeight: 142),
        ),
        error: (e, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 100),
            Center(child: Text('Error: $e')),
          ],
        ),
      ),
    );
  }
}

class _EventDriveCard extends StatelessWidget {
  final PlantationEvent event;
  const _EventDriveCard({required this.event});

  @override
  Widget build(BuildContext context) {
    final filled = (event.maxParticipants != null && event.maxParticipants! > 0)
        ? event.attendeesCount / event.maxParticipants!
        : 0.0;
    final isNearFull = filled >= 0.85;

    return GestureDetector(
      onTap: () => context.push('/action-hub/event/${event.id}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (event.mediaUrls.isNotEmpty)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(17),
                ),
                child: MediaCarousel(
                  mediaUrls: event.mediaUrls,
                  height: 160,
                  autoPlayVideo: false, // Don't auto-play in list cards
                  autoAdvance: false,   // Don't auto-swipe in list cards
                  allowVideoInitialization: false, // Prevents pipeline crashes
                ),
              )
            else
              _EventImageFallback(
                radius: const BorderRadius.vertical(top: Radius.circular(17)),
              ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Tag(
                        label: event.eventStatus ?? 'Upcoming',
                        color: AppColors.primaryBlue,
                      ),
                      if (isNearFull && !event.isAttendeeFull) ...[
                        const SizedBox(width: 8),
                        _Tag(label: 'Almost Full', color: AppColors.terracotta),
                      ],
                      if (event.isAttendeeFull) ...[
                        const SizedBox(width: 8),
                        _Tag(label: 'Full', color: AppColors.errorRed),
                      ],
                      const Spacer(),
                      if (event.isPlantationDrive)
                        const Icon(
                          Icons.park_rounded,
                          size: 16,
                          color: AppColors.forestGreen,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    event.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: AppColors.textMedium,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        event.formattedDate,
                        style: const TextStyle(
                          color: AppColors.textMedium,
                          fontSize: 12,
                        ),
                      ),
                      if (event.siteName != null) ...[
                        const SizedBox(width: 14),
                        const Icon(
                          Icons.location_on_rounded,
                          size: 13,
                          color: AppColors.textMedium,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            event.siteName!,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textMedium,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${event.attendeesCount}/${event.maxParticipants ?? '∞'} Slots Filled',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: isNearFull
                              ? AppColors.terracotta
                              : AppColors.textMedium,
                        ),
                      ),
                      Text(
                        '${(filled * 100).toInt()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: isNearFull
                              ? AppColors.terracotta
                              : AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: filled.clamp(0, 1),
                      backgroundColor: AppColors.borderLight,
                      color: isNearFull
                          ? AppColors.terracotta
                          : AppColors.primaryBlue,
                      minHeight: 6,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventImageFallback extends StatelessWidget {
  final BorderRadius? radius;
  const _EventImageFallback({this.radius});
  @override
  Widget build(BuildContext context) => Container(
    height: 120,
    width: double.infinity,
    decoration: BoxDecoration(
      color: AppColors.primaryBlue.withAlpha(15),
      borderRadius: radius,
    ),
    child: const Center(
      child: Icon(Icons.forest_rounded, color: AppColors.primaryBlue, size: 44),
    ),
  );
}

// ── Tab 2: Active Campaigns ───────────────────────────────────────────────────

class _CampaignsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(campaignsProvider);
    return RefreshIndicator.noSpinner(
      onRefresh: () async {
        await Future.wait([
          ref.refresh(campaignsProvider.future),
          ref.refresh(homeFeedProvider.future),
          ref.read(authNotifierProvider.notifier).refreshProfile(),
        ]);
      },
      child: campaigns.when(
        skipLoadingOnRefresh: false,
        data: (list) => list.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 100),
                  Center(child: Text('No active campaigns right now.')),
                ],
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                itemCount: list.length,
                itemBuilder: (_, i) => _CampaignFundingCard(campaign: list[i])
                    .animate()
                    .fadeIn(delay: (80 * i).ms)
                    .slideY(begin: 0.05, end: 0, delay: (80 * i).ms),
              ),
        loading: () => const SingleChildScrollView(
          physics: NeverScrollableScrollPhysics(),
          child: SkeletonContentCards(coverHeight: 142),
        ),
        error: (e, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 100),
            const Center(child: Text('Could not load campaigns.')),
          ],
        ),
      ),
    );
  }
}

class _CampaignFundingCard extends StatelessWidget {
  final Campaign campaign;
  const _CampaignFundingCard({required this.campaign});

  @override
  Widget build(BuildContext context) {
    final pct = campaign.progressPercent;
    final isNearlyFunded = pct >= 0.75;

    return GestureDetector(
      onTap: () => context.push('/action-hub/campaign/${campaign.id}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Campaign image/video header
            if (campaign.mediaUrls.isNotEmpty)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(17),
                ),
                child: MediaCarousel(
                  mediaUrls: campaign.mediaUrls,
                  height: 160,
                  autoPlayVideo: false, // Don't auto-play in list cards
                  autoAdvance: false,   // Don't auto-swipe in list cards
                  allowVideoInitialization: false, // Prevents pipeline crashes
                ),
              )
            else
              _CampaignImageFallback(
                radius: const BorderRadius.vertical(top: Radius.circular(17)),
              ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Tag(
                        label: (campaign.campaignStatus ?? 'Active').toUpperCase(),
                        color: AppColors.primaryBlue,
                      ),
                      if (isNearlyFunded) ...[
                        const SizedBox(width: 8),
                        _Tag(
                          label: 'Nearly Funded',
                          color: AppColors.terracotta,
                        ),
                      ],
                      const Spacer(),
                      const Icon(
                        Icons.volunteer_activism_rounded,
                        size: 16,
                        color: AppColors.primaryBlue,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    campaign.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: AppColors.textMedium,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        campaign.formattedTimeline,
                        style: const TextStyle(
                          color: AppColors.textMedium,
                          fontSize: 12,
                        ),
                      ),
                      if (campaign.projectManagerName != null && campaign.projectManagerName!.isNotEmpty) ...[
                        const SizedBox(width: 14),
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 14,
                          color: AppColors.textMedium,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            campaign.projectManagerName!,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textMedium,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (campaign.description != null && campaign.description!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      _stripHtmlIfNeeded(campaign.description!),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMedium,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: pct.clamp(0, 1),
                      backgroundColor: AppColors.borderLight,
                      color: AppColors.primaryYellow,
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '₹${_fmt(campaign.currentAmountRaised)} raised',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          Text(
                            'of ₹${_fmt(campaign.targetAmount)} goal',
                            style: const TextStyle(
                              color: AppColors.textMedium,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${(pct * 100).toInt()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                          color: isNearlyFunded
                              ? AppColors.terracotta
                              : AppColors.primaryYellow,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => context.push(
                            '/action-hub/campaign/${campaign.id}',
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            side: const BorderSide(
                              color: AppColors.borderMedium,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'View Details',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _showDonation(context),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Donate Now',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(double v) {
    if (v >= 100000) return '${(v / 100000).toStringAsFixed(1)}L';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(0)}K';
    return v.toStringAsFixed(0);
  }

  void _showDonation(BuildContext context) {
    showModalBottomSheet(
      context: context,
      // Root navigator so the sheet renders above the shell's floating nav bar.
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DonationSheet(campaign: campaign),
    );
  }
}

class _CampaignImageFallback extends StatelessWidget {
  final BorderRadius? radius;
  const _CampaignImageFallback({this.radius});
  @override
  Widget build(BuildContext context) => Container(
    height: 160,
    width: double.infinity,
    decoration: BoxDecoration(
      color: AppColors.forestGreen.withAlpha(20),
      borderRadius: radius,
    ),
    child: const Center(
      child: Icon(
        Icons.volunteer_activism_rounded,
        color: AppColors.forestGreen,
        size: 44,
      ),
    ),
  );
}

// ── Donation Sheet ────────────────────────────────────────────────────────────

class GeneralDonationButton extends StatelessWidget {
  const GeneralDonationButton({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, kMinInteractiveDimension),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
      ),
      icon: const Icon(Icons.volunteer_activism_outlined, size: 17),
      label: const Text('Support our Cause'),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const DonationSheet.general(),
      ),
    ),
  );
}

class DonationSheet extends ConsumerStatefulWidget {
  final Campaign? campaign;
  const DonationSheet({super.key, required Campaign campaign}) : campaign = campaign;
  const DonationSheet.general({super.key}) : campaign = null;

  String get recipient => campaign?.title ?? 'BlueDot organisation';
  @override
  ConsumerState<DonationSheet> createState() => _DonationSheetState();
}

class _DonationSheetState extends ConsumerState<DonationSheet> {
  int? _selected;
  final _customCtrl = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleDonate(DonationPolicy policy, int selection) async {
    if (_isSubmitting) return;

    final amount = selection == -1
        ? int.tryParse(_customCtrl.text.trim())
        : selection;
    if (amount == null || !policy.allows(amount)) {
      AppFeedback.showError(
        context,
        'Enter an amount between ₹${policy.minAmount} and ₹${policy.maxAmount}.',
      );
      return;
    }

    if (ref.read(currentUserProvider)?.panVerified != true) return;

    setState(() => _isSubmitting = true);
    try {
      final repo = ref.read(actionRepositoryProvider);

      // Step 1: Initiate donation and obtain Cashfree payment session
      final initRes = await repo.initiateDonation(
        amount: amount,
        campaignId: widget.campaign?.id,
      );

      final orderId = initRes['order_id'] as String?;
      final sessionId = initRes['payment_session_id'] as String?;
      final env = (initRes['environment'] as String?) ?? 'TEST';
      final isMock = initRes['is_mock'] == true;

      if (orderId == null) {
        throw 'Failed to initiate donation order.';
      }

      if (!mounted) return;
      // Step 2: Launch Cashfree Native Checkout (UPI Intent / Cards)
      final cfService = CashfreePaymentService();
      final cfResult = await cfService.startPayment(
        orderId: orderId,
        paymentSessionId: sessionId ?? '',
        environment: env,
        isMock: isMock,
      );

      if (!cfResult.isSuccess) {
        if (!mounted) return;
        await AppFeedback.showPaymentFailed(
          context,
          reason: cfResult.errorMessage ??
              (cfResult.isCancelled
                  ? 'Payment was cancelled.'
                  : 'Payment could not be completed.'),
          wasCancelled: cfResult.isCancelled,
        );
        return;
      }

      // Step 3: Double-Verify Payment directly with Backend
      final verifyRes = await repo.verifyDonation(orderId);
      final verifyStatus = (verifyRes['status'] as String? ?? '').toLowerCase();
      final isSettled = verifyStatus == 'success' || verifyRes['payment_status'] == 'Completed';

      if (!isSettled) {
        if (!mounted) return;

        if (verifyStatus == 'pending') {
          // Reassuring, interactive pending state dialog
          int? retryXp;
          final settledOnRetry = await AppFeedback.showPaymentPending(
            context,
            reason: (verifyRes['message'] as String?) ??
                'Payment is awaiting confirmation from your bank or UPI app.',
            onCheckStatus: () async {
              final retryRes = await repo.verifyDonation(orderId);
              retryXp = retryRes['xp_awarded'] as int?;
              return retryRes['status'] == 'success' || retryRes['payment_status'] == 'Completed';
            },
          );

          if (settledOnRetry == true) {
            // Succeeded on manual retry!
            if (!mounted) return;
            Navigator.pop(context);
            final refreshFuture = syncAppStateAfterPayment(
              ref,
              campaignId: widget.campaign?.id,
            );

            await AppFeedback.showThankYou(
              context,
              title: 'Thank You! 🌿',
              message: 'Your donation of ₹$amount towards "${widget.recipient}" was confirmed!',
              xpLabel: (retryXp ?? 0) > 0 ? '+$retryXp XP earned!' : null,
            );
            await refreshFuture;
            return;
          }

          // User opted to check later
          if (!mounted) return;
          Navigator.pop(context);
          return;
        } else if (verifyStatus == 'under_review') {
          await AppFeedback.showPaymentPending(
            context,
            isUnderReview: true,
            reason: (verifyRes['message'] as String?) ??
                'Payment is under routine review by the banking network.',
          );
          if (!mounted) return;
          Navigator.pop(context);
          return;
        } else {
          // Explicitly failed or expired
          await AppFeedback.showPaymentFailed(
            context,
            reason: (verifyRes['message'] as String?) ??
                'Payment could not be completed by your bank.',
            wasCancelled: false,
          );
          return;
        }
      }
      final xpEarned = verifyRes['xp_awarded'] as int?;

      // Dismiss the donation sheet first so the user returns to the campaign view
      if (!mounted) return;
      Navigator.pop(context);

      // Trigger immediate background sync for all impacted providers across the app:
      // Campaign progress, Home feed activity, User Profile XP, 80G Tax Vault, Badges & Leaderboard
      final refreshFuture = syncAppStateAfterPayment(
        ref,
        campaignId: widget.campaign?.id,
      );

      // Show the celebratory Thank You popup.
      // While this popup is visible, the background page re-renders with updated numbers!
      await AppFeedback.showThankYou(
        context,
        title: 'Thank You! 🌿',
        message: 'Your donation of ₹$amount towards "${widget.recipient}" was successful!',
        xpLabel: (xpEarned ?? 0) > 0 ? '+$xpEarned XP earned!' : null,
      );

      await refreshFuture;
    } catch (e) {
      if (!mounted) return;
      await AppFeedback.showPaymentFailed(
        context,
        reason: AppFeedback.messageForError(e),
        wasCancelled: false,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final policyAsync = ref.watch(donationPolicyProvider);
    final policy = policyAsync.asData?.value;
    if (policy == null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            heightFactor: 1,
            child: policyAsync.hasError
                ? TextButton(
                    onPressed: () => ref.invalidate(donationPolicyProvider),
                    child: const Text('Could not load donation amounts. Retry'),
                  )
                : const CircularProgressIndicator(),
          ),
        ),
      );
    }
    final selected =
        _selected ??
        (policy.campaignPresets.isEmpty ? -1 : policy.campaignPresets.first);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.backgroundCream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            20,
            24,
            24 + MediaQuery.of(context).viewPadding.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderMedium,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                widget.campaign == null ? 'Donate to BlueDot' : 'Support Campaign',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                widget.recipient,
                style: const TextStyle(
                  color: AppColors.textMedium,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  for (final a in [...policy.campaignPresets, -1])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: _isSubmitting ? null : () => setState(() => _selected = a),
                          child: AnimatedContainer(
                            duration: 150.ms,
                            height: 44,
                            decoration: BoxDecoration(
                              color: selected == a
                                  ? AppColors.primaryBlue
                                  : AppColors.surfaceCard,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected == a
                                    ? AppColors.primaryBlue
                                    : AppColors.borderLight,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                a == -1 ? 'Custom' : '₹$a',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: selected == a
                                      ? Colors.white
                                      : AppColors.textDark,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (selected == -1) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _customCtrl,
                  enabled: !_isSubmitting,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: 'Enter amount',
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(
                      color: AppColors.textDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const CheckoutPanField(),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSubmitting || ref.watch(currentUserProvider)?.panVerified != true
                      ? null
                      : () => _handleDonate(policy, selected),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          'Donate' +
                              (selected == -1 ? '' : ' ₹$selected'),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Shared helpers ────────────────────────────────────────────────────────────

class _Tag extends StatelessWidget {
  final String label;
  final Color color;
  const _Tag({required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withAlpha(20),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
    ),
  );
}

String _stripHtmlIfNeeded(String text) {
  final exp = RegExp(r'<[^>]*>', multiLine: true, caseSensitive: true);
  return text
      .replaceAll(exp, ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('**', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

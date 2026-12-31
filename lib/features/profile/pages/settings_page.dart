import 'package:printing/printing.dart';
import 'package:flutter/material.dart' hide Badge;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/api_client.dart';
import '../../../core/tutorials/tutorial_provider.dart';
import '../../scanner/widgets/green_lens_tutorial_sheet.dart';
import '../../scanner/widgets/photography_quality_guide_sheet.dart';
import '../../../core/services/app_update_service.dart';
import '../../../core/services/push_notification_service.dart';
import '../../../core/config/api_config.dart';
import '../../../core/widgets/server_settings_modal.dart';
import '../../../core/widgets/skeletons.dart';
import '../../auth/providers/auth_provider.dart';
import '../../action_hub/widgets/checkout_pan_field.dart';
import '../../home/data/notifications_repository.dart';
import '../../legal/services/legal_service.dart';
import '../../action_hub/data/action_repository.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/app_update_sheet.dart';

import 'package:permission_handler/permission_handler.dart';

// ── Notification preference providers ─────────────────────────────────────────

final _pushEnabledProvider = AsyncNotifierProvider<PushNotificationNotifier, bool>(PushNotificationNotifier.new);

/// Uniform notification preference toggle (Passiton standard) — syncs granular
/// keys (`drive_updates`, `badge_updates`, `donation_alerts`, `announcements`,
/// `email_enabled`) to `/api/v1/app/notifications/preferences` and updates
/// `currentUserProvider`, rolling back optimistically on API failure.
final _notifPrefProvider = NotifierProvider.family<_NotifPrefNotifier, bool, String>(_NotifPrefNotifier.new);

class _NotifPrefNotifier extends Notifier<bool> {
  final String prefKey;
  _NotifPrefNotifier(this.prefKey);

  @override
  bool build() {
    final user = ref.watch(currentUserProvider);
    return user?.preferences?[prefKey] as bool? ?? true;
  }

  Future<void> toggle(BuildContext context) async {
    final previous = state;
    final newState = !previous;
    state = newState;
    try {
      final merged = await ref.read(notificationsRepositoryProvider).updatePreferences({prefKey: newState});
      final user = ref.read(currentUserProvider);
      if (user != null) {
        final nextPrefs = Map<String, dynamic>.from(user.preferences ?? {})..addAll(merged);
        ref.read(currentUserProvider.notifier).set(user.copyWith(preferences: nextPrefs));
      }
    } catch (_) {
      state = previous;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to save notification preference. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

/// Push notification toggle — bridges the OS-level permission with the backend
/// JSONB `preferences.push_enabled` field.
///
/// Key design decisions:
///   • Uses `WidgetsBindingObserver` to auto-detect permission changes when the
///     user returns from the OS Settings app.
///   • Backend sync errors are caught and surfaced to the user via SnackBar
///     instead of silently swallowed.
///   • Does NOT set the global `authNotifierProvider` to loading — preferences
///     are a lightweight side-channel, not a global auth event.
class PushNotificationNotifier extends AsyncNotifier<bool> with WidgetsBindingObserver {
  @override
  Future<bool> build() async {
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    return _checkOsStatus();
  }

  /// Called by Flutter when the app transitions between foreground/background.
  /// When the user comes back from OS Settings, we re-check the permission and
  /// sync the delta to the backend.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      _checkOsStatus().then((isGranted) {
        if (state.value != isGranted) {
          state = AsyncValue.data(isGranted);
          _syncToBackend(isGranted);
        }
      }).catchError((_) {
        // Lifecycle observer must never throw — a network blip here is
        // non-fatal; the next resume will retry automatically.
      });
    }
  }

  Future<bool> _checkOsStatus() async {
    final status = await Permission.notification.status;
    return status.isGranted;
  }

  /// Syncs the push_enabled flag to the backend JSONB column.
  /// Errors are intentionally propagated so callers can show user feedback.
  Future<void> _syncToBackend(bool isGranted) async {
    final merged = await ref
        .read(notificationsRepositoryProvider)
        .updatePreferences({'push_enabled': isGranted});
    final user = ref.read(currentUserProvider);
    if (user != null) {
      final nextPrefs = Map<String, dynamic>.from(user.preferences ?? {})..addAll(merged);
      ref.read(currentUserProvider.notifier).set(user.copyWith(preferences: nextPrefs));
    }
    if (isGranted) {
      await ref.read(pushNotificationServiceProvider).initialize(requestPermission: true);
    }
  }

  /// The main toggle action — called from the Settings page Switch widget.
  /// Handles all three OS permission states and syncs the result to backend.
  Future<void> toggle(BuildContext context) async {
    final currentlyEnabled = state.value ?? false;

    if (!currentlyEnabled) {
      // ── Trying to turn ON ──────────────────────────────────────────
      var status = await Permission.notification.status;

      if (status.isGranted) {
        state = const AsyncValue.data(true);
        await _trySyncWithFeedback(true, context);
      } else if (status.isPermanentlyDenied) {
        if (context.mounted) _showSettingsDialog(context);
      } else {
        // First ask or soft-denied — show the native OS prompt
        status = await Permission.notification.request();
        if (status.isGranted) {
          state = const AsyncValue.data(true);
          await _trySyncWithFeedback(true, context);
        } else if (status.isPermanentlyDenied && context.mounted) {
          _showSettingsDialog(context);
        }
        // If simply denied (not permanently), we do nothing — the user can
        // try again later. No backend sync needed.
      }
    } else {
      // ── Trying to turn OFF ─────────────────────────────────────────
      state = const AsyncValue.data(false);
      await _trySyncWithFeedback(false, context);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Push notifications disabled. To fully revoke, visit OS Settings.'),
          ),
        );
      }
    }
  }

  /// Wraps `_syncToBackend` with error handling + user feedback.
  Future<void> _trySyncWithFeedback(bool value, BuildContext context) async {
    try {
      await _syncToBackend(value);
    } catch (_) {
      // Revert the UI toggle so it doesn't lie to the user
      state = AsyncValue.data(!value);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to save preference. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showSettingsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Notification Permission'),
        content: const Text(
          'Notification permission was permanently denied. '
          'Please enable it in app settings to receive notifications.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pushEnabled = ref.watch(_pushEnabledProvider);
    final pushGranted = pushEnabled.value ?? false;
    final driveUpdates = ref.watch(_notifPrefProvider('drive_updates'));
    final badgeUpdates = ref.watch(_notifPrefProvider('badge_updates'));
    final donationAlerts = ref.watch(_notifPrefProvider('donation_alerts'));
    final announcements = ref.watch(_notifPrefProvider('announcements'));
    final emailEnabled = ref.watch(_notifPrefProvider('email_enabled'));
    final appUpdate = ref.watch(appUpdateProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: const BackButton(),
      ),
      body: ListView(
        // Extra bottom padding so the last tiles scroll clear of the
        // floating bottom nav bar.
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
        children: [
          // ── Account ──────────────────────────────────────────────────
          _SectionHeader('Account'),
          _SettingsTile(
            icon: Icons.person_outline_rounded,
            label: 'Edit Profile',
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () => context.push('/profile/settings/edit'),
          ),
          _SettingsTile(
            icon: Icons.lock_outline_rounded,
            label: 'PAN Management',
            subtitle: 'Securely update your PAN for 80G receipts',
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () => _showPanSheet(context),
          ),

          if (appUpdate != null) ...[
            const _SectionHeader('App Update'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ActionChip(
                  avatar: const Icon(Icons.system_update_rounded, size: 18),
                  label: const Text('Update available'),
                  shape: const StadiumBorder(),
                  onPressed: () => AppUpdateSheet.show(context, appUpdate),
                ),
              ),
            ),
          ],

          // ── Notifications ─────────────────────────────────────────────
          _SectionHeader('Notifications'),
          _SettingsTile(
            icon: Icons.notifications_outlined,
            label: 'Push Notifications',
            subtitle: 'Master toggle for device push alerts',
            trailing: pushEnabled.when(
              data: (enabled) => Switch.adaptive(
                value: enabled,
                onChanged: (_) => ref.read(_pushEnabledProvider.notifier).toggle(context),
                activeTrackColor: AppColors.primaryBlue,
              ),
              loading: () => const AppSkeleton(child: Bone(width: 48, height: 24, borderRadius: BorderRadius.all(Radius.circular(12)))),
              error: (_, __) => const Icon(Icons.error_outline_rounded, color: AppColors.errorRed),
            ),
          ),
          _SettingsTile(
            icon: Icons.park_outlined,
            label: 'Drive & Event Updates',
            subtitle: 'Plantation drive reminders, RSVPs, check-ins',
            trailing: Switch.adaptive(
              value: pushGranted && driveUpdates,
              onChanged: pushGranted
                  ? (_) => ref.read(_notifPrefProvider('drive_updates').notifier).toggle(context)
                  : null,
              activeTrackColor: AppColors.primaryBlue,
            ),
          ),
          _SettingsTile(
            icon: Icons.workspace_premium_outlined,
            label: 'Badges & Tree Milestones',
            subtitle: 'Tree tags, badge unlocks, certificates',
            trailing: Switch.adaptive(
              value: pushGranted && badgeUpdates,
              onChanged: pushGranted
                  ? (_) => ref.read(_notifPrefProvider('badge_updates').notifier).toggle(context)
                  : null,
              activeTrackColor: AppColors.primaryBlue,
            ),
          ),
          _SettingsTile(
            icon: Icons.favorite_outline_rounded,
            label: 'Donation & 80G Alerts',
            subtitle: 'Payment confirmations & tax receipt alerts',
            trailing: Switch.adaptive(
              value: pushGranted && donationAlerts,
              onChanged: pushGranted
                  ? (_) => ref.read(_notifPrefProvider('donation_alerts').notifier).toggle(context)
                  : null,
              activeTrackColor: AppColors.primaryBlue,
            ),
          ),
          _SettingsTile(
            icon: Icons.campaign_outlined,
            label: 'Announcements',
            subtitle: 'Community broadcasts & campaign updates',
            trailing: Switch.adaptive(
              value: pushGranted && announcements,
              onChanged: pushGranted
                  ? (_) => ref.read(_notifPrefProvider('announcements').notifier).toggle(context)
                  : null,
              activeTrackColor: AppColors.primaryBlue,
            ),
          ),
          _SettingsTile(
            icon: Icons.email_outlined,
            label: 'Email Notifications',
            subtitle: 'Receipts, event reminders, newsletters',
            trailing: Switch.adaptive(
              value: emailEnabled,
              onChanged: (_) => ref.read(_notifPrefProvider('email_enabled').notifier).toggle(context),
              activeTrackColor: AppColors.primaryBlue,
            ),
          ),


          // ── Legal ─────────────────────────────────────────────────────
          // ── Server & Environment ──────────────────────────────────────
          // Developer tool: hidden in release builds (see ApiConfig.serverOverrideAllowed).
          if (ApiConfig.serverOverrideAllowed) ...[
            _SectionHeader('Server & Backend'),
            _SettingsTile(
              icon: Icons.dns_outlined,
              label: 'Backend Server',
              subtitle: ApiConfig.baseUrl,
              iconColor: AppColors.primaryBlue,
              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
              onTap: () async {
                await ServerSettingsModal.show(context);
                if (context.mounted) {
                  (context as Element).markNeedsBuild();
                }
              },
            ),
          ],

          // ── Danger zone ───────────────────────────────────────────────
          _SectionHeader('Danger Zone'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: OutlinedButton.icon(
              onPressed: () => _confirmSignOut(context, ref),
              icon: const Icon(Icons.logout_rounded, color: AppColors.errorRed),
              label: const Text('Sign Out', style: TextStyle(color: AppColors.errorRed, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                side: BorderSide(color: AppColors.errorRed.withAlpha(120)),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            child: OutlinedButton.icon(
              onPressed: () => _confirmDeleteAccount(context, ref),
              icon: const Icon(Icons.delete_forever_rounded, color: AppColors.errorRed),
              label: const Text('Delete Account', style: TextStyle(color: AppColors.errorRed, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                backgroundColor: AppColors.errorRed.withAlpha(10),
                side: const BorderSide(color: AppColors.errorRed),
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPanSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      // Root navigator so the sheet renders above the shell's floating nav bar.
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.backgroundCream,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _PanManagementSheet(),
    );
  }

  void _confirmSignOut(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign Out?', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text('You will be returned to the login screen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await ref.read(authNotifierProvider.notifier).signOut();
              if (context.mounted) context.go('/login');
            },
            child: const Text('Sign Out', style: TextStyle(color: AppColors.errorRed)),
          ),
        ],
      ),
    );
  }

  /// Shows a typed-confirmation dialog for permanent account deletion.
  ///
  /// Design decisions:
  ///   • The user must type "DELETE" to unlock the button — prevents accidental
  ///     taps on a permanent, irreversible action.
  ///   • The dialog stays open with a loading spinner while the request runs,
  ///     preventing double-taps and giving clear feedback.
  ///   • Uses the **page's** BuildContext (captured via `pageContext`) for
  ///     SnackBars and navigation, NOT the dialog's context which becomes
  ///     unmounted after `Navigator.pop`.
  ///   • `barrierDismissible: false` during deletion ensures the user can't
  ///     dismiss the dialog mid-request.
  void _confirmDeleteAccount(BuildContext pageContext, WidgetRef ref) {
    showDialog(
      context: pageContext,
      barrierDismissible: true,
      builder: (dialogContext) => _DeleteAccountDialog(
        pageContext: pageContext,
        ref: ref,
      ),
    );
  }
}

// ── Delete Account Confirmation Dialog ────────────────────────────────────────

/// Typed-confirmation dialog that requires the user to type "DELETE" before
/// the action is enabled. Shows a loading spinner inside the dialog while the
/// request is in flight, preventing double-taps and accidental dismissal.
class _DeleteAccountDialog extends StatefulWidget {
  /// The **page's** BuildContext — used for SnackBars and navigation after the
  /// dialog is dismissed. The dialog's own context becomes unmounted after pop.
  final BuildContext pageContext;
  final WidgetRef ref;

  const _DeleteAccountDialog({
    required this.pageContext,
    required this.ref,
  });

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();
  bool _isDeleting = false;

  /// True only when the user has typed exactly "DELETE" (case-insensitive).
  bool get _isConfirmed => _controller.text.trim().toUpperCase() == 'DELETE';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _performDeletion() async {
    setState(() => _isDeleting = true);

    try {
      await widget.ref.read(authNotifierProvider.notifier).deleteAccount();

      // Dismiss the dialog first, then navigate using the page's context.
      if (mounted) Navigator.pop(context);
      if (widget.pageContext.mounted) {
        widget.pageContext.go('/login');
      }
    } catch (e) {
      // Deletion failed — dismiss loading and show an error on the page.
      if (mounted) {
        setState(() => _isDeleting = false);
      }
      if (widget.pageContext.mounted) {
        ScaffoldMessenger.of(widget.pageContext).showSnackBar(
          SnackBar(
            content: Text('Failed to delete account: $e'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Block back-gesture / barrier-tap while the request is in flight.
      canPop: !_isDeleting,
      child: AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.errorRed, size: 24),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Delete Account?',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.errorRed),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This will permanently delete all your data, scans, and badges. '
              'Your tax receipts and impact points will be anonymized. '
              'This action cannot be undone.',
              style: TextStyle(fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 20),
            const Text(
              'Type DELETE to confirm:',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              enabled: !_isDeleting,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: 'DELETE',
                hintStyle: TextStyle(color: Colors.grey.shade400),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppColors.errorRed.withAlpha(100)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.errorRed, width: 1.5),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _isDeleting ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: (_isConfirmed && !_isDeleting) ? _performDeletion : null,
            icon: _isDeleting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.delete_forever_rounded, size: 18),
            label: Text(_isDeleting ? 'Deleting...' : 'Delete My Account'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorRed,
              disabledBackgroundColor: AppColors.errorRed.withAlpha(80),
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}

// ── PAN Management Sheet ──────────────────────────────────────────────────────

class _PanManagementSheet extends StatelessWidget {
  const _PanManagementSheet();

  @override
  Widget build(BuildContext context) => const SafeArea(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: CheckoutPanField(manage: true),
    ),
  );
}

// ── 80G Tax Vault Page ────────────────────────────────────────────────────────

final donationsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.get(ApiConfig.donations, requireAuth: true);
  final data = res['data'] as List<dynamic>;
  return data.map((e) => e as Map<String, dynamic>).toList();
});

class TaxVaultPage extends ConsumerWidget {
  const TaxVaultPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donationsAsync = ref.watch(donationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('80G Tax Vault'),
        leading: const BackButton(),
      ),
      body: Column(
        children: [
          // Info banner
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.forestGreen.withAlpha(15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.forestGreen.withAlpha(50)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: AppColors.forestGreen, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Download issued 80G receipts and check the status of each donation.',
                    style: const TextStyle(color: AppColors.forestGreen, fontSize: 12, height: 1.5),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn().slideY(begin: 0.05, end: 0),

          const SizedBox(height: 8),

          // Donation list
          Expanded(
            child: donationsAsync.when(
              loading: () => const SingleChildScrollView(child: SkeletonContentCards()),
              error: (e, st) => Center(child: Text('Error loading donations: $e')),
              data: (donations) {
                if (donations.isEmpty) {
                  return const Center(
                    child: Text('You have not made any donations yet.', style: TextStyle(color: Colors.grey)),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  itemCount: donations.length,
                  itemBuilder: (_, i) => _DonationReceiptCard(data: donations[i])
                      .animate()
                      .fadeIn(delay: (100 * i).ms)
                      .slideY(begin: 0.05, end: 0, delay: (100 * i).ms),
                );
              },
            ),
          ),

        ],
      ),
    );
  }
}

class _DonationReceiptCard extends ConsumerStatefulWidget {
  final Map<String, dynamic> data;
  const _DonationReceiptCard({required this.data});

  @override
  ConsumerState<_DonationReceiptCard> createState() => _DonationReceiptCardState();
}

class _DonationReceiptCardState extends ConsumerState<_DonationReceiptCard> {
  bool _verifying = false;

  Color _badgeColor(String status) {
    switch (status) {
      case 'Receipt Ready':
        return AppColors.forestGreen;
      case 'Awaiting issuance':
        return AppColors.primaryBlue;
      case 'PAN required':
        return AppColors.warningAmber;
      case 'Pending Confirmation':
      case 'Pending':
        return Colors.amber.shade800;
      case 'Under Review':
        return Colors.teal;
      case 'Refunded':
        return Colors.purple.shade700;
      case 'Failed':
      case 'Cancelled':
      default:
        return AppColors.errorRed;
    }
  }

  Future<void> _verifyOrder(String orderId) async {
    setState(() => _verifying = true);
    try {
      final repo = ref.read(actionRepositoryProvider);
      final res = await repo.verifyDonation(orderId);
      final status = (res['status'] as String? ?? '').toLowerCase();
      if (!mounted) return;

      if (status == 'success' || res['payment_status'] == 'Completed') {
        AppFeedback.showSuccess(context, 'Payment confirmed! 80G receipt is ready.');
        ref.refresh(donationsProvider);
      } else if (status == 'pending') {
        AppFeedback.showPaymentPending(
          context,
          reason: res['message'] ?? 'Still awaiting bank confirmation.',
          onCheckStatus: () async {
            final retry = await repo.verifyDonation(orderId);
            final ok = retry['status'] == 'success' || retry['payment_status'] == 'Completed';
            if (ok) ref.refresh(donationsProvider);
            return ok;
          },
        );
      } else {
        AppFeedback.showPaymentFailed(
          context,
          reason: res['message'] ?? 'Transaction could not be confirmed.',
        );
        ref.refresh(donationsProvider);
      }
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showError(context, e);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = (widget.data['status'] as String?) ?? 'Pending';
    final isReady = status == 'Receipt Ready';
    final isPendingBank = status == 'Pending Confirmation' || status == 'Pending';
    final amount = widget.data['amount'] != null ? (widget.data['amount'] as num).toInt() : 0;
    final receiptId = widget.data['receipt_id'] ?? widget.data['id'];
    final orderId = widget.data['order_id'] as String?;
    final color = _badgeColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.data['campaign'] ?? 'General Donation',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('₹$amount', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryBlue, fontSize: 16)),
              const SizedBox(width: 12),
              Text(widget.data['date'] as String, style: const TextStyle(color: AppColors.textMedium, fontSize: 13)),
            ],
          ),
          if (receiptId != null) ...[
            const SizedBox(height: 4),
            Text(receiptId as String, style: const TextStyle(color: AppColors.textLight, fontSize: 11, fontFamily: 'monospace')),
          ],
          if (isReady && widget.data['receipt_url'] != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton.icon(
                onPressed: () async {
                  try {
                    final path = widget.data['receipt_url'] as String;
                    final bytes = await ref.read(apiClientProvider).downloadApiPdf(path);
                    if (!context.mounted) return;
                    await Printing.layoutPdf(
                      onLayout: (_) async => bytes,
                      name: 'BlueDot_80G.pdf',
                    );
                  } catch (_) {
                    if (context.mounted) {
                      AppFeedback.showError(context, 'Could not download the receipt. Try again.');
                    }
                  }
                },
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                label: const Text('Download 80G PDF', style: TextStyle(fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.forestGreen,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ] else if (isPendingBank && orderId != null && orderId.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 38,
              child: OutlinedButton.icon(
                onPressed: _verifying ? null : () => _verifyOrder(orderId),
                icon: _verifying
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryBlue),
                      )
                    : const Icon(Icons.refresh_rounded, size: 16, color: AppColors.primaryBlue),
                label: Text(
                  _verifying ? 'Checking with Bank...' : 'Verify Bank Settlement',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                ),
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: AppColors.primaryBlue),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Shared layout components ──────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
        child: Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textLight,
            letterSpacing: 1.2,
          ),
        ),
      );
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget trailing;
  final Color? iconColor;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.label,
    this.subtitle,
    this.trailing = const SizedBox.shrink(),
    this.iconColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: (iconColor ?? AppColors.primaryBlue).withAlpha(15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: iconColor ?? AppColors.primaryBlue, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: AppColors.textDark)),
                        if (subtitle != null)
                          Text(subtitle!, style: const TextStyle(color: AppColors.textMedium, fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing,
                ],
              ),
            ),
          ),
        ),
      );
}

class ProfileAboutSection extends StatelessWidget {
  const ProfileAboutSection({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _SectionHeader('About'),
      _SettingsTile(
        icon: Icons.info_outline,
        label: 'About Bluedot',
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
        onTap: () => context.push('/about-bluedot'),
      ),
    ],
  );
}

class ProfileTaxSection extends StatelessWidget {
  const ProfileTaxSection({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _SectionHeader('Tax & Compliance'),
      _SettingsTile(
        icon: Icons.receipt_long_rounded,
        label: '80G Tax Vault',
        subtitle: 'View donations & download tax receipts',
        iconColor: AppColors.forestGreen,
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.forestGreen.withAlpha(20),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text('View', style: TextStyle(color: AppColors.forestGreen, fontWeight: FontWeight.w600, fontSize: 12)),
        ),
        onTap: () => context.push('/profile/settings/tax-vault'),
      ),
      _SettingsTile(
        icon: Icons.workspace_premium_outlined,
        label: 'My Certificates',
        subtitle: 'Volunteer contribution certificates',
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
        onTap: () => context.push('/profile/settings/certificates'),
      ),
    ],
  );
}

class ProfileHelpTutorialsSection extends ConsumerWidget {
  const ProfileHelpTutorialsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader('Help & Tutorials'),
          _SettingsTile(
            icon: Icons.explore_outlined,
            label: 'Explore BlueDot',
            subtitle: 'Replay the 5-page mission & feature overview',
            iconColor: AppColors.primaryBlue,
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () => context.push('/onboarding?replay=1'),
          ),
          _SettingsTile(
            icon: Icons.auto_awesome_outlined,
            label: 'Replay Feature Walkthrough',
            subtitle: 'Interactive spotlight tour on Home',
            iconColor: AppColors.primaryGreen,
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () {
              context.go('/home');
              Future<void>.delayed(const Duration(milliseconds: 180), () {
                ref.read(walkthroughReplayProvider.notifier).trigger();
              });
            },
          ),
          _SettingsTile(
            icon: Icons.camera_alt_outlined,
            label: 'How to Scan a Tree',
            subtitle: 'Step-by-step Green Lens tagging tutorial',
            iconColor: AppColors.forestGreen,
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () => GreenLensTutorialSheet.show(context, replayOnly: true),
          ),
          _SettingsTile(
            icon: Icons.tips_and_updates_outlined,
            label: 'Photography Tips',
            subtitle: 'Photo quality guide & reference examples',
            iconColor: AppColors.warningAmber,
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () => PhotographyQualityGuideSheet.show(context),
          ),
        ],
      );
}

class ProfileLegalSection extends ConsumerWidget {
  const ProfileLegalSection({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _SectionHeader('Legal'),
          _SettingsTile(
            icon: Icons.description_outlined,
            label: 'Terms & Conditions',
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () => context.push('/profile/settings/terms'),
          ),
          _SettingsTile(
            icon: Icons.privacy_tip_outlined,
            label: 'Privacy Policy',
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () => context.push('/profile/settings/privacy'),
          ),
          _SettingsTile(
            icon: Icons.article_outlined,
            label: '80G Exemption Details',
            trailing: const Icon(Icons.open_in_new_rounded, size: 16, color: AppColors.textLight),
            onTap: () => _openUrl('https://bluedot.org/80g'),
          ),
          _SettingsTile(
            icon: Icons.download_outlined,
            label: 'Export My Data (DPDP Act)',
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textLight),
            onTap: () => _handleExportData(context, ref),
          ),

  ]);
  void _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _handleExportData(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export My Data (DPDP Act)', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryBlue)),
        content: const Text(
          'Under the Digital Personal Data Protection Act 2023, you have the right to obtain a copy of all personal data held by BlueDot, including your profile, donations history, 80G tax receipt links, and tree planting contributions.\n\nWould you like to initiate this export?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Submitting export request...'), duration: Duration(seconds: 1)),
              );

              final success = await ref.read(legalServiceProvider).requestDataExport();
              if (context.mounted) {
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Data export request submitted! Your records are being compiled.'),
                      backgroundColor: AppColors.successGreen,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Failed to initiate export. Please try again later.'),
                      backgroundColor: AppColors.errorRed,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            child: const Text('Export Data'),
          ),
        ],
      ),
    );
  }

}


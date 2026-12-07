import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/api_client.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/in_app_camera_page.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/action_repository.dart';
import '../../../core/utils/image_cache_size.dart';

class SuggestSitePage extends ConsumerStatefulWidget {
  const SuggestSitePage({super.key});

  @override
  ConsumerState<SuggestSitePage> createState() => _SuggestSitePageState();
}

class _SuggestSitePageState extends ConsumerState<SuggestSitePage> {
  final _formKey = GlobalKey<FormState>();
  final _descController = TextEditingController();
  final List<File> _photos = [];
  Position? _position;
  bool _isSubmitting = false;
  bool _locationFetched = false;
  bool _showSuggestForm = false;

  List<Map<String, dynamic>> _communitySites = [];
  bool _loadingCommunity = true;
  bool _nearMeOnly = false;

  static const int _maxPhotos = 5;

  String get _guideSeenKey {
    final userId = ref.read(currentUserProvider)?.id;
    return 'site_suggestion_guide_seen_${userId ?? 'guest'}';
  }

  @override
  void initState() {
    super.initState();
    _getLocation();
    _loadCommunitySites();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowHowItWorksSheet();
    });
  }

  Future<void> _maybeShowHowItWorksSheet() async {
    final prefs = await SharedPreferences.getInstance();
    final alreadySeen = prefs.getBool(_guideSeenKey) ?? false;
    if (!alreadySeen && mounted) {
      _showHowItWorksSheet(isFirstTime: true);
    }
  }

  Future<void> _loadCommunitySites() async {
    if (!mounted) return;
    setState(() => _loadingCommunity = true);
    try {
      final items = await ref
          .read(actionRepositoryProvider)
          .fetchCommunitySuggestions(
            lat: _position?.latitude,
            lng: _position?.longitude,
            radiusKm: _nearMeOnly && _position != null ? 25 : null,
          );
      if (mounted) {
        setState(() {
          _communitySites = items;
          _loadingCommunity = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingCommunity = false);
    }
  }

  Future<void> _showHowItWorksSheet({bool isFirstTime = false}) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: !isFirstTime,
      enableDrag: !isFirstTime,
      backgroundColor: Colors.transparent,
      builder: (_) => _SiteSuggestionGuideSheet(
        isFirstTime: isFirstTime,
        onConfirm: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool(_guideSeenKey, true);
        },
      ),
    );
  }

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  Future<void> _getLocation() async {
    await Permission.locationWhenInUse.request();
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      setState(() {
        _position = pos;
        _locationFetched = true;
      });
      _loadCommunitySites();
    } catch (_) {
      setState(() => _locationFetched = true);
    }
  }

  Future<void> _searchLocation() async {
    final result = await showDialog<Position>(
      context: context,
      builder: (_) => const _LocationSearchDialog(),
    );
    if (result != null) {
      setState(() {
        _position = result;
        _locationFetched = true;
      });
    }
  }

  Future<void> _capturePhotos() async {
    final remaining = _maxPhotos - _photos.length;
    if (remaining <= 0) return;
    final shots = await openInAppCamera(
      context,
      maxImages: remaining,
      title: 'Photograph the Site',
    );
    if (shots.isNotEmpty) {
      setState(() => _photos.addAll(shots.take(remaining)));
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_position == null) {
      AppFeedback.showError(
        context,
        'We couldn\'t get your location. Tap the refresh icon to try again.',
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final result = await ref
          .read(actionRepositoryProvider)
          .suggestSite(
            description: _descController.text.trim(),
            lat: _position!.latitude,
            lng: _position!.longitude,
            images: _photos,
          );
      if (!mounted) return;

      final message =
          result['message'] as String? ??
          'Our team will review your suggestion. You\'ll earn more XP when it\'s approved!';
      final awarded = result['points_awarded'];

      // Thank the contributor before returning to the site options view.
      await AppFeedback.showThankYou(
        context,
        title: 'Thank You! 🌱',
        message: message,
        xpLabel: (awarded is num && awarded > 0) ? '+$awarded XP earned' : null,
      );
      if (mounted) {
        setState(() {
          _photos.clear();
          _descController.clear();
          _showSuggestForm = false;
        });
        _loadCommunitySites();
      }
    } catch (e) {
      if (!mounted) return;
      // A 409 means this spot is already a suggestion/site — not a user error.
      // Reassure them it's being looked at rather than showing a red error.
      if (e is ApiException && e.statusCode == 409) {
        await AppFeedback.showThankYou(
          context,
          title: 'Already on Our Radar 🌍',
          message:
              'Thanks for spotting this! This location is already under '
              'consideration — our team is reviewing it for proper use.',
        );
        if (mounted) {
          setState(() => _showSuggestForm = false);
        }
      } else {
        AppFeedback.showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_showSuggestForm,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _showSuggestForm) {
          setState(() => _showSuggestForm = false);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_showSuggestForm ? 'Suggest a Site' : 'Eco Spots'),
          leading: BackButton(
            onPressed: () {
              if (_showSuggestForm) {
                setState(() => _showSuggestForm = false);
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.help_outline_rounded),
              tooltip: 'How it works',
              onPressed: () => _showHowItWorksSheet(isFirstTime: false),
            ),
          ],
        ),
        body: SingleChildScrollView(
          // Bottom padding clears the floating nav bar.
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 130),
          child: _showSuggestForm
              ? _buildSuggestForm(context)
              : _buildOptionsLanding(context),
        ),
      ),
    );
  }

  Widget _buildOptionsLanding(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Option 1: Prominent "Suggest a Site" card & button at the top
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.forestGreen.withAlpha(18),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.forestGreen.withAlpha(65)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.forestGreen.withAlpha(32),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.add_location_alt_rounded,
                      color: AppColors.forestGreen,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Suggest a Site',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Earn +5 XP on submit & +20 XP when approved',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.forestGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Spotted a site that needs cleanup, restoration, or tree plantation? Tag its location and photos — our team will review and classify it.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textMedium,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    setState(() => _showSuggestForm = true);
                    if (_position == null) _getLocation();
                  },
                  icon: const Icon(Icons.add_location_alt_rounded),
                  label: const Text('Suggest a Site'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const Divider(),
        const SizedBox(height: 20),

        // Option 2: Admin-approved Community Sites below
        ..._buildCommunitySitesSection(),
      ],
    );
  }

  Widget _buildSuggestForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Info banner (tappable to view detailed guide)
          GestureDetector(
            onTap: () => _showHowItWorksSheet(isFirstTime: false),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.forestGreen.withAlpha(20),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.forestGreen.withAlpha(60)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.forestGreen,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Tag any spot needing cleanup or restoration — our admin team will verify whether it becomes a cleanup site, plantation site, or community event.',
                      style: TextStyle(
                        color: AppColors.forestGreen,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.forestGreen.withAlpha(150),
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Photo capture (in-app camera, up to _maxPhotos)
          Row(
            children: [
              Text(
                'Photos',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 6),
              Text(
                '(${_photos.length}/$_maxPhotos)',
                style: const TextStyle(
                  color: AppColors.textLight,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_photos.isEmpty)
            GestureDetector(
              onTap: _capturePhotos,
              child: Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight, width: 1.5),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_a_photo_rounded,
                      size: 40,
                      color: AppColors.slateBlue.withAlpha(150),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tap to take photos',
                      style: TextStyle(color: AppColors.textMedium),
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: 110,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount:
                    _photos.length + (_photos.length < _maxPhotos ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  // Trailing "add more" tile
                  if (i == _photos.length) {
                    return GestureDetector(
                      onTap: _capturePhotos,
                      child: Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceCard,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.borderLight,
                            width: 1.5,
                          ),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_rounded,
                              color: AppColors.slateBlue,
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Add',
                              style: TextStyle(
                                color: AppColors.textMedium,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.file(
                          _photos[i],
                          width: 110,
                          height: 110,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: GestureDetector(
                          onTap: () => setState(() => _photos.removeAt(i)),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(3),
                            child: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          const SizedBox(height: 20),

          // GPS location
          Text(
            'GPS Location',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                Icon(
                  _locationFetched
                      ? ((_position != null)
                            ? Icons.location_on_rounded
                            : Icons.location_off_rounded)
                      : Icons.my_location_rounded,
                  color: _position != null
                      ? AppColors.forestGreen
                      : AppColors.textLight,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _position != null
                        ? '${_position!.latitude.toStringAsFixed(5)}, ${_position!.longitude.toStringAsFixed(5)}'
                        : _locationFetched
                        ? 'Could not get location'
                        : 'Fetching location...',
                    style: TextStyle(
                      color: _position != null
                          ? AppColors.textDark
                          : AppColors.textLight,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (!_locationFetched)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                if (_locationFetched) ...[
                  IconButton(
                    icon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.primaryBlue,
                      size: 20,
                    ),
                    tooltip: 'Search for a location manually',
                    onPressed: _searchLocation,
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.my_location_rounded,
                      color: AppColors.primaryBlue,
                      size: 20,
                    ),
                    tooltip: 'Use current GPS location',
                    onPressed: _getLocation,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Description
          Text(
            'Description',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _descController,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText:
                  'Describe the site — why is it suitable for restoration? What type of land is it?',
            ),
            validator: (v) => (v == null || v.trim().length < 20)
                ? 'Please provide at least 20 characters'
                : null,
          ),
          const SizedBox(height: 32),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: const Text('Submit Site Suggestion'),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildCommunitySitesSection() {
    return [
      // Community Cleanup & Restoration Sites
      Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Community Approved Sites',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Approved spots shared by the community. Tap any site for details and directions.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textMedium),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.primaryBlue,
            ),
            tooltip: 'Refresh sites',
            onPressed: _loadCommunitySites,
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          ChoiceChip(
            label: const Text('All Areas'),
            selected: !_nearMeOnly,
            onSelected: (_) {
              setState(() => _nearMeOnly = false);
              _loadCommunitySites();
            },
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: const Text('Near Me (25 km)'),
            selected: _nearMeOnly,
            onSelected: _position == null
                ? null
                : (_) {
                    setState(() => _nearMeOnly = true);
                    _loadCommunitySites();
                  },
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (_loadingCommunity)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_communitySites.isEmpty)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Text(
            _nearMeOnly
                ? 'No published cleanup sites within 25 km yet. Try switching to All Areas!'
                : 'No community cleanup sites published yet. Be the first to suggest one above!',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMedium, fontSize: 13),
          ),
        )
      else
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _communitySites.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, index) {
            final site = _communitySites[index];
            final isCleanup = site['site_type'] == 'cleanup';
            final distKm = site['distance_km'];
            final thumb = site['image_url'] as String?;
            final submittedBy =
                (site['submitted_by_name'] as String?) ?? 'BlueDot Member';
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => _CommunitySiteDetailSheet(site: site),
              ),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (thumb != null && thumb.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          thumb,
                          width: 76,
                          height: 76,
                          fit: BoxFit.cover,
                          cacheWidth: coverCacheWidth(context, 76, 76),
                          errorBuilder: (_, _, _) => Container(
                            width: 76,
                            height: 76,
                            color: AppColors.borderLight,
                            child: const Icon(
                              Icons.image_not_supported_outlined,
                              color: AppColors.textLight,
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: AppColors.forestGreen.withAlpha(20),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          isCleanup
                              ? Icons.cleaning_services_rounded
                              : Icons.park_rounded,
                          color: isCleanup
                              ? Colors.amber.shade800
                              : AppColors.forestGreen,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isCleanup
                                      ? Colors.amber.withAlpha(45)
                                      : AppColors.forestGreen.withAlpha(30),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isCleanup ? 'Cleanup' : 'Plantation',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isCleanup
                                        ? Colors.amber.shade900
                                        : AppColors.forestGreen,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (distKm is num)
                                Text(
                                  '${distKm.toStringAsFixed(1)} km away',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            (site['description'] as String?) ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textDark,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Suggested by $submittedBy',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
    ];
  }
}

class _LocationSearchDialog extends StatefulWidget {
  const _LocationSearchDialog();
  @override
  State<_LocationSearchDialog> createState() => _LocationSearchDialogState();
}

class _LocationSearchDialogState extends State<_LocationSearchDialog> {
  final _controller = TextEditingController();
  List<dynamic> _results = [];
  bool _searching = false;
  String? _error;

  Future<void> _search() async {
    final query = _controller.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _searching = true;
      _error = null;
    });

    try {
      final res = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/search?format=json&q=${Uri.encodeComponent(query)}&limit=5',
        ),
      );

      if (res.statusCode == 200) {
        if (mounted) setState(() => _results = json.decode(res.body));
      } else {
        if (mounted) setState(() => _error = 'Failed to load results.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Network error. Please try again.');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Search Location',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'Enter city or landmark...',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search_rounded),
                  onPressed: _search,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_searching)
              const CircularProgressIndicator()
            else if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red))
            else if (_results.isEmpty)
              const Text('No results', style: TextStyle(color: Colors.grey))
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 250),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _results.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (_, i) {
                    final item = _results[i];
                    return ListTile(
                      title: Text(
                        item['display_name'] ?? 'Unknown',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        final lat = double.tryParse(item['lat'].toString());
                        final lon = double.tryParse(item['lon'].toString());
                        if (lat != null && lon != null) {
                          // Return a dummy Position object with the selected lat/lon
                          Navigator.of(context).pop(
                            Position(
                              latitude: lat,
                              longitude: lon,
                              timestamp: DateTime.now(),
                              accuracy: 0,
                              altitude: 0,
                              heading: 0,
                              speed: 0,
                              speedAccuracy: 0,
                              altitudeAccuracy: 0,
                              headingAccuracy: 0,
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// HOW IT WORKS & PURPOSE BOTTOM SHEET
// ─────────────────────────────────────────────────────────────────────────────

class _SiteSuggestionGuideSheet extends StatefulWidget {
  final bool isFirstTime;
  final Future<void> Function() onConfirm;

  const _SiteSuggestionGuideSheet({
    required this.isFirstTime,
    required this.onConfirm,
  });

  @override
  State<_SiteSuggestionGuideSheet> createState() =>
      _SiteSuggestionGuideSheetState();
}

class _SiteSuggestionGuideSheetState extends State<_SiteSuggestionGuideSheet> {
  late int _secondsRemaining;
  Timer? _timer;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _secondsRemaining = widget.isFirstTime ? 5 : 0;
    if (_secondsRemaining > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_secondsRemaining <= 1) {
          timer.cancel();
          setState(() => _secondsRemaining = 0);
        } else {
          setState(() => _secondsRemaining -= 1);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    if (_secondsRemaining > 0 || _saving) return;
    setState(() => _saving = true);
    await widget.onConfirm();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.isFirstTime,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(
          24,
          12,
          24,
          MediaQuery.of(context).padding.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderMedium,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Header with icon badge
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3EB),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.add_location_alt_rounded,
                      color: Color(0xFF386641),
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Eco Spots — Suggest & Visit',
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                            letterSpacing: -0.3,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Tag new spots or visit listed sites',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Purpose / What this page does
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7FAF7),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Icon(Icons.eco_rounded, color: Color(0xFF386641), size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Spotted an empty plot, dry lake bed, or degraded barren land? '
                        'By submitting its location and photos, you flag it for BlueDot arborists to evaluate, verify feasibility, and organize community tree plantation drives!',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textDark,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Text(
                'How It Works (4 Simple Steps)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 14),

              // Step 1
              _buildStepItem(
                icon: Icons.camera_alt_rounded,
                iconColor: AppColors.primaryBlue,
                iconBg: const Color(0xFFEEF1FD),
                stepNumber: '1',
                title: 'Take 1 to 5 Ground Photos',
                description:
                    'Capture soil condition, open space, and surroundings to help us assess viability.',
              ),
              const SizedBox(height: 14),

              // Step 2
              _buildStepItem(
                icon: Icons.my_location_rounded,
                iconColor: const Color(0xFFD4931A),
                iconBg: const Color(0xFFFEF4E2),
                stepNumber: '2',
                title: 'Verify GPS Coordinates',
                description:
                    'We auto-pin your spot, or you can search and refine the exact location on the map.',
              ),
              const SizedBox(height: 14),

              // Step 3
              _buildStepItem(
                icon: Icons.edit_note_rounded,
                iconColor: const Color(0xFFC76D4D),
                iconBg: const Color(0xFFFDF0EC),
                stepNumber: '3',
                title: 'Describe Land & Water Access',
                description:
                    'Mention nearby water sources, fencing, public access, or soil conditions.',
              ),
              const SizedBox(height: 14),

              // Step 4
              _buildStepItem(
                icon: Icons.volunteer_activism_rounded,
                iconColor: const Color(0xFF386641),
                iconBg: const Color(0xFFEAF3EB),
                stepNumber: '4',
                title: 'Verification & Plantation Drive',
                description:
                    'Our forestry team validates the site. Approved sites host community plantation drives where you earn XP!',
              ),
              const SizedBox(height: 18),

              // XP Bonus Card
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.ecoIndexBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.ecoIndexBorder),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.stars_rounded,
                      color: Color(0xFFC2851B),
                      size: 22,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Earn +5 XP immediately upon submission, and +20 XP when your site is approved!',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF634D21),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Action Button (disabled with 5s countdown on first visit)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: (_secondsRemaining > 0 || _saving)
                      ? null
                      : _handleConfirm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.borderMedium,
                    disabledForegroundColor: AppColors.textMedium,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    _secondsRemaining > 0
                        ? 'Suggest a Site ($_secondsRemaining s)'
                        : 'Suggest a Site',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildStepItem({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String stepNumber,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
          child: Center(child: Icon(icon, color: iconColor, size: 19)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMedium,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommunitySiteDetailSheet extends StatelessWidget {
  final Map<String, dynamic> site;
  const _CommunitySiteDetailSheet({required this.site});

  Future<void> _openInMaps() async {
    final lat = site['latitude'];
    final lng = site['longitude'];
    if (lat == null || lng == null) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCleanup = site['site_type'] == 'cleanup';
    final images =
        (site['image_urls'] as List?)?.whereType<String>().toList() ?? [];
    final description = (site['description'] as String?) ?? '';
    final submittedBy =
        (site['submitted_by_name'] as String?) ?? 'BlueDot Member';
    final distKm = site['distance_km'];
    final lat = site['latitude'];
    final lng = site['longitude'];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: AppColors.backgroundCream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.borderLight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isCleanup
                              ? Colors.amber.withAlpha(45)
                              : AppColors.forestGreen.withAlpha(30),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isCleanup ? 'Cleanup Site' : 'Plantation Site',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isCleanup
                                ? Colors.amber.shade900
                                : AppColors.forestGreen,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (distKm is num)
                        Text(
                          '${distKm.toStringAsFixed(1)} km away',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (images.isNotEmpty) ...[
                    SizedBox(
                      height: 180,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: images.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            images[i],
                            width: 240,
                            height: 180,
                            fit: BoxFit.cover,
                            cacheWidth: coverCacheWidth(context, 240, 180),
                            errorBuilder: (_, _, _) => Container(
                              width: 240,
                              height: 180,
                              color: AppColors.borderLight,
                              child: const Icon(
                                Icons.image_not_supported_outlined,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  const Text(
                    'Site Details',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textLight,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: AppColors.textDark,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 18,
                        color: AppColors.textMedium,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Suggested by $submittedBy',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                  if (lat != null && lng != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: AppColors.textMedium,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${(lat as num).toStringAsFixed(5)}, ${(lng as num).toStringAsFixed(5)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _openInMaps,
                        icon: const Icon(Icons.directions_rounded),
                        label: const Text('Open in Maps'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

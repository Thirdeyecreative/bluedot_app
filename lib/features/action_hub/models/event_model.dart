class PlantationEvent {
  final String id;
  final String title;
  final String? description;
  final String? eventDate;
  final String? eventEndTime;
  final String? eventStatus;
  final String? siteName;
  final String? eventTypeName;
  final int? maxParticipants;
  final int? volunteersRequired;
  final int attendeesCount;
  final int volunteersCount;
  final int? spotsLeft;
  final int? volunteerSpotsLeft;
  final int treesTarget;
  final int treesPlanted;
  final List<String> mediaUrls;
  final bool isPlantationDrive;
  final bool isUserRsvped;
  final bool isUserVolunteered;
  final bool isUserCheckedIn;
  final bool isUserCheckedOut;
  final String? userCheckedInAt;
  final String? userCheckedOutAt;
  final int? certificateDurationMinutes;
  final bool volunteerLocationRequired;
  final bool volunteerTreeVerified;

  const PlantationEvent({
    required this.id,
    required this.title,
    this.description,
    this.eventDate,
    this.eventEndTime,
    this.eventStatus,
    this.siteName,
    this.eventTypeName,
    this.maxParticipants,
    this.volunteersRequired,
    this.attendeesCount = 0,
    this.volunteersCount = 0,
    this.spotsLeft,
    this.volunteerSpotsLeft,
    this.treesTarget = 0,
    this.treesPlanted = 0,
    this.mediaUrls = const [],
    this.isPlantationDrive = false,
    this.isUserRsvped = false,
    this.isUserVolunteered = false,
    this.isUserCheckedIn = false,
    this.isUserCheckedOut = false,
    this.userCheckedInAt,
    this.userCheckedOutAt,
    this.certificateDurationMinutes,
    this.volunteerLocationRequired = false,
    this.volunteerTreeVerified = false,
  });

  factory PlantationEvent.fromJson(Map<String, dynamic> json) => PlantationEvent(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        description: json['description'] as String?,
        eventDate: json['event_date'] as String?,
        eventEndTime: json['event_end_time'] as String?,
        volunteerLocationRequired: json['volunteer_location_required'] == true,
        volunteerTreeVerified: json['volunteer_tree_verified'] == true,
        eventStatus: json['event_status'] as String?,
        siteName: json['site_name'] as String?,
        eventTypeName: json['event_type_name'] as String?,
        maxParticipants: json['max_participants'] as int?,
        volunteersRequired: json['volunteers_required'] as int?,
        attendeesCount: json['attendees_count'] as int? ?? 0,
        volunteersCount: json['volunteers_count'] as int? ?? 0,
        spotsLeft: json['spots_left'] as int?,
        volunteerSpotsLeft: json['volunteer_spots_left'] as int?,
        treesTarget: json['trees_target'] as int? ?? 0,
        treesPlanted: json['trees_planted'] as int? ?? 0,
        mediaUrls: (json['media_urls'] as List<dynamic>?)
            ?.where((e) => e is String && (e as String).isNotEmpty)
            .cast<String>()
            .toList() ?? [],
        isPlantationDrive: json['is_plantation_drive'] as bool? ?? false,
        isUserRsvped: json['is_user_rsvped'] as bool? ?? false,
        isUserVolunteered: json['is_user_volunteered'] as bool? ?? false,
        isUserCheckedIn: json['is_user_checked_in'] as bool? ?? false,
        isUserCheckedOut: json['is_user_checked_out'] as bool? ?? false,
        userCheckedInAt: json['user_checked_in_at'] as String?,
        userCheckedOutAt: json['user_checked_out_at'] as String?,
        certificateDurationMinutes: json['certificate_duration_minutes'] as int?,
      );

  String? get thumbnailUrl => mediaUrls.isNotEmpty ? mediaUrls.first : null;

  String get formattedDate {
    if (eventDate == null) return 'TBD';
    try {
      final dt = DateTime.parse(eventDate!);
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
    } catch (_) {
      return eventDate!;
    }
  }

  bool get isAttendeeFull => maxParticipants != null && attendeesCount >= maxParticipants!;
  bool get isVolunteerFull => volunteersRequired != null && volunteersCount >= volunteersRequired!;

  /// Human-readable duration string, e.g. "2h 30m" or "45m".
  String? get formattedDuration {
    if (certificateDurationMinutes == null) return null;
    final h = certificateDurationMinutes! ~/ 60;
    final m = certificateDurationMinutes! % 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  PlantationEvent copyWith({
    bool? isUserRsvped,
    bool? isUserVolunteered,
    bool? isUserCheckedIn,
    bool? isUserCheckedOut,
    int? attendeesCount,
    int? volunteersCount,
    int? spotsLeft,
    int? volunteerSpotsLeft,
    int? certificateDurationMinutes,
  }) =>
      PlantationEvent(
        id: id,
        title: title,
        description: description,
        eventDate: eventDate,
        eventEndTime: eventEndTime,
        volunteerLocationRequired: volunteerLocationRequired,
        volunteerTreeVerified: volunteerTreeVerified,
        eventStatus: eventStatus,
        siteName: siteName,
        eventTypeName: eventTypeName,
        maxParticipants: maxParticipants,
        volunteersRequired: volunteersRequired,
        attendeesCount: attendeesCount ?? this.attendeesCount,
        volunteersCount: volunteersCount ?? this.volunteersCount,
        spotsLeft: spotsLeft ?? this.spotsLeft,
        volunteerSpotsLeft: volunteerSpotsLeft ?? this.volunteerSpotsLeft,
        treesTarget: treesTarget,
        treesPlanted: treesPlanted,
        mediaUrls: mediaUrls,
        isPlantationDrive: isPlantationDrive,
        isUserRsvped: isUserRsvped ?? this.isUserRsvped,
        isUserVolunteered: isUserVolunteered ?? this.isUserVolunteered,
        isUserCheckedIn: isUserCheckedIn ?? this.isUserCheckedIn,
        isUserCheckedOut: isUserCheckedOut ?? this.isUserCheckedOut,
        userCheckedInAt: userCheckedInAt,
        userCheckedOutAt: userCheckedOutAt,
        certificateDurationMinutes: certificateDurationMinutes ?? this.certificateDurationMinutes,
      );
}

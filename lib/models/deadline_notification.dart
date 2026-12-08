/// Model Notifikasi Tenggat Waktu Beasiswa
class DeadlineNotification {
  final String key;
  final String scholarshipId;
  final String scholarshipName;
  final String reminderWindow; // '7d', '3d', '1d', '0d', 'expired'
  final String title;
  final String message;
  final DateTime deadline;
  final bool isExpired;
  final bool isRead;
  final DateTime createdAt;

  const DeadlineNotification({
    required this.key,
    required this.scholarshipId,
    required this.scholarshipName,
    required this.reminderWindow,
    required this.title,
    required this.message,
    required this.deadline,
    this.isExpired = false,
    this.isRead = false,
    required this.createdAt,
  });

  DeadlineNotification copyWith({bool? isRead}) {
    return DeadlineNotification(
      key: key,
      scholarshipId: scholarshipId,
      scholarshipName: scholarshipName,
      reminderWindow: reminderWindow,
      title: title,
      message: message,
      deadline: deadline,
      isExpired: isExpired,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

enum WarrantyStatus { submitted, review, approved, rejected }

WarrantyStatus warrantyStatusFromApi(String? value) {
  switch (value) {
    case 'review':
      return WarrantyStatus.review;
    case 'approved':
      return WarrantyStatus.approved;
    case 'rejected':
      return WarrantyStatus.rejected;
    case 'submitted':
    default:
      return WarrantyStatus.submitted;
  }
}

class UserAccount {
  const UserAccount({
    required this.id,
    required this.fullName,
    required this.email,
    this.city,
  });

  final String id;
  final String fullName;
  final String email;
  final String? city;

  factory UserAccount.fromApiJson(Map<String, dynamic> json) {
    return UserAccount(
      id: json['id'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      city: json['city'] as String?,
    );
  }

  Map<String, dynamic> toLocalJson() {
    return {
      'id': id,
      'full_name': fullName,
      'email': email,
      'city': city,
    };
  }
}

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.user,
  });

  final String accessToken;
  final UserAccount user;

  factory AuthSession.fromApiJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['access_token'] as String? ?? '',
      user: UserAccount.fromApiJson(json['user'] as Map<String, dynamic>? ?? const {}),
    );
  }

  factory AuthSession.fromLocalJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['access_token'] as String? ?? '',
      user: UserAccount.fromApiJson(json['user'] as Map<String, dynamic>? ?? const {}),
    );
  }

  Map<String, dynamic> toLocalJson() {
    return {
      'access_token': accessToken,
      'user': user.toLocalJson(),
    };
  }
}

class WarrantyItem {
  const WarrantyItem({
    required this.id,
    required this.productName,
    required this.serialNumber,
    required this.marketplace,
    required this.status,
    required this.bonusPoints,
    this.brand,
    this.purchaseCity,
    this.purchaseDate,
    this.note,
    this.warrantyNumber,
    this.approvedAt,
    this.expiresAt,
    this.rejectionReason,
    this.certificateFileId,
    this.reviewFileId,
    this.userPhone,
  });

  final String id;
  final String productName;
  final String serialNumber;
  final String marketplace;
  final WarrantyStatus status;
  final int bonusPoints;
  final String? brand;
  final String? purchaseCity;
  final String? purchaseDate;
  final String? note;
  final String? warrantyNumber;
  final String? approvedAt;
  final String? expiresAt;
  final String? rejectionReason;
  final String? certificateFileId;
  final String? reviewFileId;
  final String? userPhone;

  factory WarrantyItem.fromApiJson(Map<String, dynamic> json) {
    return WarrantyItem(
      id: json['id'] as String? ?? '',
      productName: json['product_name'] as String? ?? 'Категория',
      serialNumber: json['serial_number'] as String? ?? '',
      marketplace: json['marketplace'] as String? ?? '',
      status: warrantyStatusFromApi(json['status'] as String?),
      bonusPoints: json['bonus_points'] as int? ?? 0,
      brand: json['brand'] as String?,
      purchaseCity: json['purchase_city'] as String?,
      purchaseDate: json['purchase_date'] as String?,
      note: json['note'] as String?,
      warrantyNumber: json['warranty_number'] as String?,
      approvedAt: json['approved_at'] as String?,
      expiresAt: json['expires_at'] as String?,
      rejectionReason: json['rejection_reason'] as String?,
      certificateFileId: json['certificate_file_id'] as String?,
      reviewFileId: json['review_file_id'] as String?,
      userPhone: (json['user'] as Map<String, dynamic>?)?['phone'] as String?,
    );
  }

  String get statusLabel {
    switch (status) {
      case WarrantyStatus.submitted:
        return 'Новая';
      case WarrantyStatus.review:
        return 'На проверке';
      case WarrantyStatus.approved:
        return 'Гарантия активна';
      case WarrantyStatus.rejected:
        return 'Отклонено';
    }
  }

  String? get visibleAdminText {
    final text = status == WarrantyStatus.rejected ? rejectionReason ?? note : note;
    if (text == null || text.trim().isEmpty) return null;
    return text.trim();
  }

  bool get hasCertificate => certificateFileId != null && certificateFileId!.trim().isNotEmpty;
}

class WarrantyDraft {
  WarrantyDraft({
    required this.emailVerificationId,
    required this.productName,
    required this.serialNumber,
    required this.marketplace,
    this.city,
    required this.reviewFileId,
    this.brand = 'ARIKO',
  });

  final String emailVerificationId;
  final String productName;
  final String serialNumber;
  final String marketplace;
  final String? city;
  final String reviewFileId;
  final String? brand;

  Map<String, dynamic> toApiJson() {
    return {
      'email_verification_id': emailVerificationId,
      'product_name': productName,
      'brand': brand,
      'serial_number': serialNumber,
      'marketplace': marketplace,
      if (city != null && city!.trim().isNotEmpty) 'purchase_city': city,
      'purchase_date': DateTime.now().toIso8601String().substring(0, 10),
      'review_file_id': reviewFileId,
    };
  }
}

class UploadResult {
  const UploadResult({
    required this.fileId,
    required this.filename,
    required this.contentType,
    required this.size,
    required this.downloadUrl,
  });

  final String fileId;
  final String filename;
  final String contentType;
  final int size;
  final String downloadUrl;

  factory UploadResult.fromApiJson(Map<String, dynamic> json) {
    return UploadResult(
      fileId: json['file_id'] as String? ?? '',
      filename: json['filename'] as String? ?? '',
      contentType: json['content_type'] as String? ?? '',
      size: json['size'] as int? ?? 0,
      downloadUrl: json['download_url'] as String? ?? '',
    );
  }
}

class AudienceLeadDraft {
  AudienceLeadDraft({
    required this.fullName,
    this.email,
    required this.interest,
  });

  final String fullName;
  final String? email;
  final String interest;

  Map<String, dynamic> toApiJson() {
    return {
      'full_name': fullName,
      'email': email == null || email!.isEmpty ? null : email,
      'source': 'waitlist',
      'interest': interest,
    };
  }
}

/// Independently upgradeable model for the user's personal identity & photo.
class SelfProfileIdentity {
  final String fullName;
  final String? headlineOrDetails;
  final String? phone;
  final String? email;
  final String? address;
  final String? encryptedPhotoPath;

  const SelfProfileIdentity({
    this.fullName = '',
    this.headlineOrDetails,
    this.phone,
    this.email,
    this.address,
    this.encryptedPhotoPath,
  });

  SelfProfileIdentity copyWith({
    String? fullName,
    String? headlineOrDetails,
    String? phone,
    String? email,
    String? address,
    String? encryptedPhotoPath,
  }) {
    return SelfProfileIdentity(
      fullName: fullName ?? this.fullName,
      headlineOrDetails: headlineOrDetails ?? this.headlineOrDetails,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      encryptedPhotoPath: encryptedPhotoPath ?? this.encryptedPhotoPath,
    );
  }

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'headlineOrDetails': headlineOrDetails,
        'phone': phone,
        'email': email,
        'address': address,
        'encryptedPhotoPath': encryptedPhotoPath,
      };

  factory SelfProfileIdentity.fromJson(Map<String, dynamic> map) {
    return SelfProfileIdentity(
      fullName: (map['fullName'] as String?) ?? '',
      headlineOrDetails: map['headlineOrDetails'] as String?,
      phone: map['phone'] as String?,
      email: map['email'] as String?,
      address: map['address'] as String?,
      encryptedPhotoPath: map['encryptedPhotoPath'] as String?,
    );
  }
}

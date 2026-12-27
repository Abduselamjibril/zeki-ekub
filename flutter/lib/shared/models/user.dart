class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.role,
    this.address,
    this.guarantorName,
    this.guarantorPhone,
    this.isActive = true,
  });

  final int id;
  final String fullName;
  final String phoneNumber;
  final String role;
  final String? address;
  final String? guarantorName;
  final String? guarantorPhone;
  final bool isActive;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] as num).toInt(),
      fullName: json['full_name']?.toString() ?? '',
      phoneNumber: json['phone_number']?.toString() ?? '',
      role: json['role']?.toString() ?? 'MEMBER',
      address: json['address']?.toString(),
      guarantorName: json['guarantor_name']?.toString(),
      guarantorPhone: json['guarantor_phone']?.toString(),
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

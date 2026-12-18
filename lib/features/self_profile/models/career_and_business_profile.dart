import '../../../core/money/money.dart';

enum EmploymentType {
  governmentJob('government_job'),
  privateJob('private_job'),
  selfBusiness('self_business'),
  mixed('mixed'),
  other('other');

  final String value;
  const EmploymentType(this.value);

  static EmploymentType fromValue(String? raw) {
    return EmploymentType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => EmploymentType.other,
    );
  }
}

/// Details of a single private job (supports holding multiple private jobs).
class PrivateJobEntry {
  final String id;
  final String companyName;
  final String roleTitle;
  final String sector; // IT, Banking, Retail, Healthcare, Education, etc.
  final Money monthlySalary;

  const PrivateJobEntry({
    required this.id,
    required this.companyName,
    required this.roleTitle,
    required this.sector,
    this.monthlySalary = Money.zero,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'companyName': companyName,
        'roleTitle': roleTitle,
        'sector': sector,
        'monthlySalaryPaise': monthlySalary.paise,
      };

  factory PrivateJobEntry.fromJson(Map<String, dynamic> map) {
    return PrivateJobEntry(
      id: map['id'] as String,
      companyName: map['companyName'] as String,
      roleTitle: (map['roleTitle'] as String?) ?? '',
      sector: (map['sector'] as String?) ?? '',
      monthlySalary: Money((map['monthlySalaryPaise'] as int?) ?? 0),
    );
  }
}

/// Details of a single self-owned business (supports running multiple businesses).
class SelfBusinessEntry {
  final String id;
  final String businessName;
  final String sector; // Retail, Agriculture, Transport, Textile, Services, etc.
  final Money estimatedMonthlyNetIncome;

  const SelfBusinessEntry({
    required this.id,
    required this.businessName,
    required this.sector,
    this.estimatedMonthlyNetIncome = Money.zero,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'businessName': businessName,
        'sector': sector,
        'estimatedMonthlyNetIncomePaise': estimatedMonthlyNetIncome.paise,
      };

  factory SelfBusinessEntry.fromJson(Map<String, dynamic> map) {
    return SelfBusinessEntry(
      id: map['id'] as String,
      businessName: map['businessName'] as String,
      sector: (map['sector'] as String?) ?? '',
      estimatedMonthlyNetIncome:
          Money((map['estimatedMonthlyNetIncomePaise'] as int?) ?? 0),
    );
  }
}

/// Independently upgradeable model for Government Job, Private Jobs & Self Businesses.
class CareerAndBusinessProfile {
  final EmploymentType employmentType;
  final String primarySector;
  final String? govtDepartment;
  final String? govtDesignation;
  final List<PrivateJobEntry> privateJobs;
  final List<SelfBusinessEntry> selfBusinesses;

  const CareerAndBusinessProfile({
    this.employmentType = EmploymentType.other,
    this.primarySector = '',
    this.govtDepartment,
    this.govtDesignation,
    this.privateJobs = const [],
    this.selfBusinesses = const [],
  });

  int get privateJobCount => privateJobs.length;
  int get selfBusinessCount => selfBusinesses.length;

  CareerAndBusinessProfile copyWith({
    EmploymentType? employmentType,
    String? primarySector,
    String? govtDepartment,
    String? govtDesignation,
    List<PrivateJobEntry>? privateJobs,
    List<SelfBusinessEntry>? selfBusinesses,
  }) {
    return CareerAndBusinessProfile(
      employmentType: employmentType ?? this.employmentType,
      primarySector: primarySector ?? this.primarySector,
      govtDepartment: govtDepartment ?? this.govtDepartment,
      govtDesignation: govtDesignation ?? this.govtDesignation,
      privateJobs: privateJobs ?? this.privateJobs,
      selfBusinesses: selfBusinesses ?? this.selfBusinesses,
    );
  }

  Map<String, dynamic> toJson() => {
        'employmentType': employmentType.value,
        'primarySector': primarySector,
        'govtDepartment': govtDepartment,
        'govtDesignation': govtDesignation,
        'privateJobs': privateJobs.map((e) => e.toJson()).toList(),
        'selfBusinesses': selfBusinesses.map((e) => e.toJson()).toList(),
      };

  factory CareerAndBusinessProfile.fromJson(Map<String, dynamic> map) {
    return CareerAndBusinessProfile(
      employmentType:
          EmploymentType.fromValue(map['employmentType'] as String?),
      primarySector: (map['primarySector'] as String?) ?? '',
      govtDepartment: map['govtDepartment'] as String?,
      govtDesignation: map['govtDesignation'] as String?,
      privateJobs: (map['privateJobs'] as List? ?? const [])
          .map((e) => PrivateJobEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      selfBusinesses: (map['selfBusinesses'] as List? ?? const [])
          .map((e) => SelfBusinessEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class CitizenUser {
  final int id;
  final String fullName;
  final String email;
  final String? phone;
  final String? district;
  final String preferredLanguage;
  final bool emailVerified;
  final bool browserNotificationsEnabled;
  final bool deletionRequested;
  final DateTime? deletionRequestedAt;
  final DateTime createdAt;

  CitizenUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.district,
    required this.preferredLanguage,
    required this.emailVerified,
    required this.browserNotificationsEnabled,
    required this.deletionRequested,
    this.deletionRequestedAt,
    required this.createdAt,
  });

  factory CitizenUser.fromJson(Map<String, dynamic> json) => CitizenUser(
        id: json['id'] as int,
        fullName: json['full_name'] as String? ?? '',
        email: json['email'] as String? ?? '',
        phone: json['phone'] as String?,
        district: json['district'] as String?,
        preferredLanguage: json['preferred_language'] as String? ?? 'en',
        emailVerified: json['email_verified'] as bool? ?? false,
        browserNotificationsEnabled:
            json['browser_notifications_enabled'] as bool? ?? true,
        deletionRequested: json['deletion_requested'] as bool? ?? false,
        deletionRequestedAt: json['deletion_requested_at'] != null
            ? DateTime.tryParse(json['deletion_requested_at'].toString())
            : null,
        createdAt: DateTime.tryParse(json['created_at'].toString()) ??
            DateTime.now(),
      );
}

class ServiceRequirementModel {
  final int id;
  final String code;
  final String titleEn;
  final String titleSi;
  final String titleTa;
  final String descriptionEn;
  final String descriptionSi;
  final String descriptionTa;
  final bool isMandatory;
  final String? conditionKey;
  final String? conditionValue;
  final List<String> expectedKeywords;
  final List<String> requiredFields;
  final int sortOrder;

  ServiceRequirementModel({
    required this.id,
    required this.code,
    required this.titleEn,
    required this.titleSi,
    required this.titleTa,
    required this.descriptionEn,
    required this.descriptionSi,
    required this.descriptionTa,
    required this.isMandatory,
    this.conditionKey,
    this.conditionValue,
    required this.expectedKeywords,
    required this.requiredFields,
    required this.sortOrder,
  });

  String titleFor(String lang) =>
      lang == 'si' ? titleSi : (lang == 'ta' ? titleTa : titleEn);

  String descriptionFor(String lang) =>
      lang == 'si' ? descriptionSi : (lang == 'ta' ? descriptionTa : descriptionEn);

  factory ServiceRequirementModel.fromJson(Map<String, dynamic> json) =>
      ServiceRequirementModel(
        id: json['id'] as int,
        code: json['code'] as String? ?? '',
        titleEn: json['title_en'] as String? ?? '',
        titleSi: json['title_si'] as String? ?? '',
        titleTa: json['title_ta'] as String? ?? '',
        descriptionEn: json['description_en'] as String? ?? '',
        descriptionSi: json['description_si'] as String? ?? '',
        descriptionTa: json['description_ta'] as String? ?? '',
        isMandatory: json['is_mandatory'] as bool? ?? true,
        conditionKey: json['condition_key'] as String?,
        conditionValue: json['condition_value'] as String?,
        expectedKeywords: List<String>.from(json['expected_keywords_json'] ?? []),
        requiredFields: List<String>.from(json['required_fields_json'] ?? []),
        sortOrder: json['sort_order'] as int? ?? 1,
      );
}

class ServiceQuestionModel {
  final int id;
  final String questionKey;
  final String questionEn;
  final String questionSi;
  final String questionTa;
  final String inputType;
  final List<Map<String, dynamic>> options;
  final String? helpTextEn;
  final int sortOrder;

  ServiceQuestionModel({
    required this.id,
    required this.questionKey,
    required this.questionEn,
    required this.questionSi,
    required this.questionTa,
    required this.inputType,
    required this.options,
    this.helpTextEn,
    required this.sortOrder,
  });

  String questionFor(String lang) =>
      lang == 'si' ? questionSi : (lang == 'ta' ? questionTa : questionEn);

  String optionLabel(Map<String, dynamic> opt, String lang) {
    final key = 'label_$lang';
    return (opt[key] ?? opt['label_en'] ?? opt['value'] ?? '').toString();
  }

  factory ServiceQuestionModel.fromJson(Map<String, dynamic> json) =>
      ServiceQuestionModel(
        id: json['id'] as int,
        questionKey: json['question_key'] as String? ?? '',
        questionEn: json['question_en'] as String? ?? '',
        questionSi: json['question_si'] as String? ?? '',
        questionTa: json['question_ta'] as String? ?? '',
        inputType: json['input_type'] as String? ?? 'single_choice',
        options: List<Map<String, dynamic>>.from(
            (json['options_json'] as List? ?? []).map((e) => Map<String, dynamic>.from(e))),
        helpTextEn: json['help_text_en'] as String?,
        sortOrder: json['sort_order'] as int? ?? 1,
      );
}

class ServiceModel {
  final int id;
  final String slug;
  final String code;
  final String nameEn;
  final String nameSi;
  final String nameTa;
  final String category;
  final String descriptionEn;
  final String descriptionSi;
  final String descriptionTa;
  final List<String> preparationSteps;
  final int estimatedDurationMins;
  final String officialSourceHint;
  final int readinessThresholdPct;
  final String iconName;
  final List<ServiceRequirementModel> requirements;
  final List<ServiceQuestionModel> questions;

  ServiceModel({
    required this.id,
    required this.slug,
    required this.code,
    required this.nameEn,
    required this.nameSi,
    required this.nameTa,
    required this.category,
    required this.descriptionEn,
    required this.descriptionSi,
    required this.descriptionTa,
    required this.preparationSteps,
    required this.estimatedDurationMins,
    required this.officialSourceHint,
    required this.readinessThresholdPct,
    required this.iconName,
    required this.requirements,
    required this.questions,
  });

  String nameFor(String lang) =>
      lang == 'si' ? nameSi : (lang == 'ta' ? nameTa : nameEn);

  String descriptionFor(String lang) =>
      lang == 'si' ? descriptionSi : (lang == 'ta' ? descriptionTa : descriptionEn);

  factory ServiceModel.fromJson(Map<String, dynamic> json) => ServiceModel(
        id: json['id'] as int,
        slug: json['slug'] as String? ?? '',
        code: json['code'] as String? ?? '',
        nameEn: json['name_en'] as String? ?? '',
        nameSi: json['name_si'] as String? ?? '',
        nameTa: json['name_ta'] as String? ?? '',
        category: json['category'] as String? ?? '',
        descriptionEn: json['description_en'] as String? ?? '',
        descriptionSi: json['description_si'] as String? ?? '',
        descriptionTa: json['description_ta'] as String? ?? '',
        preparationSteps:
            List<String>.from(json['preparation_steps_json'] ?? []),
        estimatedDurationMins: json['estimated_duration_mins'] as int? ?? 15,
        officialSourceHint: json['official_source_hint'] as String? ?? '',
        readinessThresholdPct: json['readiness_threshold_pct'] as int? ?? 65,
        iconName: json['icon_name'] as String? ?? 'description',
        requirements: (json['requirements'] as List? ?? [])
            .map((e) => ServiceRequirementModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        questions: (json['questions'] as List? ?? [])
            .map((e) => ServiceQuestionModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class OCRResultModel {
  final int id;
  final int documentId;
  final String engineUsed;
  final String extractedText;
  final double confidenceScore;
  final bool isReadable;
  final List<String> matchedKeywords;
  final List<String> missingFields;
  final String preliminaryStatus;
  final String summaryNotes;
  final String disclaimerText;
  final DateTime processedAt;

  OCRResultModel({
    required this.id,
    required this.documentId,
    required this.engineUsed,
    required this.extractedText,
    required this.confidenceScore,
    required this.isReadable,
    required this.matchedKeywords,
    required this.missingFields,
    required this.preliminaryStatus,
    required this.summaryNotes,
    required this.disclaimerText,
    required this.processedAt,
  });

  factory OCRResultModel.fromJson(Map<String, dynamic> json) => OCRResultModel(
        id: json['id'] as int,
        documentId: json['document_id'] as int,
        engineUsed: json['engine_used'] as String? ?? 'OCR',
        extractedText: json['extracted_text'] as String? ?? '',
        confidenceScore: (json['confidence_score'] as num?)?.toDouble() ?? 0.0,
        isReadable: json['is_readable'] as bool? ?? false,
        matchedKeywords: List<String>.from(json['matched_keywords_json'] ?? []),
        missingFields: List<String>.from(json['missing_fields_json'] ?? []),
        preliminaryStatus: json['preliminary_status'] as String? ?? 'Needs Review',
        summaryNotes: json['summary_notes'] as String? ?? '',
        disclaimerText: json['disclaimer_text'] as String? ?? '',
        processedAt: DateTime.tryParse(json['processed_at'].toString()) ??
            DateTime.now(),
      );
}

class DocumentModel {
  final int id;
  final int? preparationId;
  final int? requirementId;
  final String? requirementTitle;
  final String originalFilename;
  final String mimeType;
  final int fileSizeBytes;
  final int version;
  final DateTime uploadedAt;
  final DateTime updatedAt;
  final OCRResultModel? latestOcr;

  DocumentModel({
    required this.id,
    this.preparationId,
    this.requirementId,
    this.requirementTitle,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.version,
    required this.uploadedAt,
    required this.updatedAt,
    this.latestOcr,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json) => DocumentModel(
        id: json['id'] as int,
        preparationId: json['preparation_id'] as int?,
        requirementId: json['requirement_id'] as int?,
        requirementTitle: json['requirement_title'] as String?,
        originalFilename: json['original_filename'] as String? ?? '',
        mimeType: json['mime_type'] as String? ?? '',
        fileSizeBytes: json['file_size_bytes'] as int? ?? 0,
        version: json['version'] as int? ?? 1,
        uploadedAt: DateTime.tryParse(json['uploaded_at'].toString()) ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(json['updated_at'].toString()) ??
            DateTime.now(),
        latestOcr: json['latest_ocr'] != null
            ? OCRResultModel.fromJson(Map<String, dynamic>.from(json['latest_ocr']))
            : null,
      );
}

class ChecklistItemModel {
  final int id;
  final int requirementId;
  final String code;
  final String titleEn;
  final String titleSi;
  final String titleTa;
  final String descriptionEn;
  final bool isRequired;
  final String status;
  final String? notes;
  final int? documentId;
  final String? documentFilename;
  final String? ocrStatus;

  ChecklistItemModel({
    required this.id,
    required this.requirementId,
    required this.code,
    required this.titleEn,
    required this.titleSi,
    required this.titleTa,
    required this.descriptionEn,
    required this.isRequired,
    required this.status,
    this.notes,
    this.documentId,
    this.documentFilename,
    this.ocrStatus,
  });

  String titleFor(String lang) =>
      lang == 'si' ? titleSi : (lang == 'ta' ? titleTa : titleEn);

  factory ChecklistItemModel.fromJson(Map<String, dynamic> json) =>
      ChecklistItemModel(
        id: json['id'] as int,
        requirementId: json['requirement_id'] as int,
        code: json['code'] as String? ?? '',
        titleEn: json['title_en'] as String? ?? '',
        titleSi: json['title_si'] as String? ?? '',
        titleTa: json['title_ta'] as String? ?? '',
        descriptionEn: json['description_en'] as String? ?? '',
        isRequired: json['is_required'] as bool? ?? true,
        status: json['status'] as String? ?? 'pending',
        notes: json['notes'] as String?,
        documentId: json['document_id'] as int?,
        documentFilename: json['document_filename'] as String?,
        ocrStatus: json['ocr_status'] as String?,
      );
}

class ReadinessModel {
  final int preparationId;
  final int serviceId;
  final String serviceName;
  final double readinessPercentage;
  final int thresholdPercentage;
  final int totalRequired;
  final int completedRequired;
  final bool bookingEligible;
  final List<Map<String, dynamic>> completedItems;
  final List<Map<String, dynamic>> missingItems;
  final List<String> recommendations;
  final DateTime calculatedAt;

  ReadinessModel({
    required this.preparationId,
    required this.serviceId,
    required this.serviceName,
    required this.readinessPercentage,
    required this.thresholdPercentage,
    required this.totalRequired,
    required this.completedRequired,
    required this.bookingEligible,
    required this.completedItems,
    required this.missingItems,
    required this.recommendations,
    required this.calculatedAt,
  });

  factory ReadinessModel.fromJson(Map<String, dynamic> json) => ReadinessModel(
        preparationId: json['preparation_id'] as int,
        serviceId: json['service_id'] as int,
        serviceName: json['service_name'] as String? ?? '',
        readinessPercentage:
            (json['readiness_percentage'] as num?)?.toDouble() ?? 0.0,
        thresholdPercentage: json['threshold_percentage'] as int? ?? 65,
        totalRequired: json['total_required'] as int? ?? 0,
        completedRequired: json['completed_required'] as int? ?? 0,
        bookingEligible: json['booking_eligible'] as bool? ?? false,
        completedItems: List<Map<String, dynamic>>.from(
            (json['completed_items'] as List? ?? [])
                .map((e) => Map<String, dynamic>.from(e))),
        missingItems: List<Map<String, dynamic>>.from(
            (json['missing_items'] as List? ?? [])
                .map((e) => Map<String, dynamic>.from(e))),
        recommendations: List<String>.from(json['recommendations'] ?? []),
        calculatedAt: DateTime.tryParse(json['calculated_at'].toString()) ??
            DateTime.now(),
      );
}

class PreparationModel {
  final int id;
  final int serviceId;
  final String serviceNameEn;
  final String serviceNameSi;
  final String serviceNameTa;
  final String serviceSlug;
  final String language;
  final String status;
  final String? aiSummary;
  final List<String> aiNextSteps;
  final String? aiProviderUsed;
  final List<Map<String, dynamic>> responses;
  final List<ChecklistItemModel> checklistItems;
  final ReadinessModel? readiness;
  final DateTime createdAt;
  final DateTime updatedAt;

  PreparationModel({
    required this.id,
    required this.serviceId,
    required this.serviceNameEn,
    required this.serviceNameSi,
    required this.serviceNameTa,
    required this.serviceSlug,
    required this.language,
    required this.status,
    this.aiSummary,
    required this.aiNextSteps,
    this.aiProviderUsed,
    required this.responses,
    required this.checklistItems,
    this.readiness,
    required this.createdAt,
    required this.updatedAt,
  });

  String serviceNameFor(String lang) =>
      lang == 'si' ? serviceNameSi : (lang == 'ta' ? serviceNameTa : serviceNameEn);

  factory PreparationModel.fromJson(Map<String, dynamic> json) =>
      PreparationModel(
        id: json['id'] as int,
        serviceId: json['service_id'] as int,
        serviceNameEn: json['service_name_en'] as String? ?? '',
        serviceNameSi: json['service_name_si'] as String? ?? '',
        serviceNameTa: json['service_name_ta'] as String? ?? '',
        serviceSlug: json['service_slug'] as String? ?? '',
        language: json['language'] as String? ?? 'en',
        status: json['status'] as String? ?? 'in_progress',
        aiSummary: json['ai_summary'] as String?,
        aiNextSteps: List<String>.from(json['ai_next_steps'] ?? []),
        aiProviderUsed: json['ai_provider_used'] as String?,
        responses: List<Map<String, dynamic>>.from(
            (json['responses'] as List? ?? [])
                .map((e) => Map<String, dynamic>.from(e))),
        checklistItems: (json['checklist_items'] as List? ?? [])
            .map((e) => ChecklistItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        readiness: json['readiness'] != null
            ? ReadinessModel.fromJson(Map<String, dynamic>.from(json['readiness']))
            : null,
        createdAt: DateTime.tryParse(json['created_at'].toString()) ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(json['updated_at'].toString()) ??
            DateTime.now(),
      );
}

class ServiceCentreModel {
  final int id;
  final String code;
  final String name;
  final String district;
  final String province;
  final String address;
  final String phoneSimulated;
  final String operatingHours;
  final int activeCounters;
  final List<String> supportedServiceSlugs;

  ServiceCentreModel({
    required this.id,
    required this.code,
    required this.name,
    required this.district,
    required this.province,
    required this.address,
    required this.phoneSimulated,
    required this.operatingHours,
    required this.activeCounters,
    required this.supportedServiceSlugs,
  });

  factory ServiceCentreModel.fromJson(Map<String, dynamic> json) =>
      ServiceCentreModel(
        id: json['id'] as int,
        code: json['code'] as String? ?? '',
        name: json['name'] as String? ?? '',
        district: json['district'] as String? ?? '',
        province: json['province'] as String? ?? '',
        address: json['address'] as String? ?? '',
        phoneSimulated: json['phone_simulated'] as String? ?? '',
        operatingHours: json['operating_hours'] as String? ?? '',
        activeCounters: json['active_counters'] as int? ?? 4,
        supportedServiceSlugs:
            List<String>.from(json['supported_service_slugs_json'] ?? []),
      );
}

class AppointmentSlotModel {
  final int id;
  final int centreId;
  final int serviceId;
  final String slotDate;
  final String startTime;
  final String endTime;
  final int capacity;
  final int bookedCount;
  final int remainingCapacity;
  final bool isAvailable;

  AppointmentSlotModel({
    required this.id,
    required this.centreId,
    required this.serviceId,
    required this.slotDate,
    required this.startTime,
    required this.endTime,
    required this.capacity,
    required this.bookedCount,
    required this.remainingCapacity,
    required this.isAvailable,
  });

  factory AppointmentSlotModel.fromJson(Map<String, dynamic> json) =>
      AppointmentSlotModel(
        id: json['id'] as int,
        centreId: json['centre_id'] as int,
        serviceId: json['service_id'] as int,
        slotDate: json['slot_date'] as String? ?? '',
        startTime: json['start_time'] as String? ?? '',
        endTime: json['end_time'] as String? ?? '',
        capacity: json['capacity'] as int? ?? 5,
        bookedCount: json['booked_count'] as int? ?? 0,
        remainingCapacity: json['remaining_capacity'] as int? ?? 0,
        isAvailable: json['is_available'] as bool? ?? false,
      );
}

class AppointmentModel {
  final int id;
  final String referenceNumber;
  final int? preparationId;
  final int serviceId;
  final String serviceName;
  final String serviceCode;
  final int centreId;
  final String centreName;
  final String centreDistrict;
  final int slotId;
  final String scheduledDate;
  final String scheduledStartTime;
  final String scheduledEndTime;
  final String status;
  final double readinessPctAtBooking;
  final String? notes;
  final bool hasActiveToken;
  final int? activeTokenId;

  AppointmentModel({
    required this.id,
    required this.referenceNumber,
    this.preparationId,
    required this.serviceId,
    required this.serviceName,
    required this.serviceCode,
    required this.centreId,
    required this.centreName,
    required this.centreDistrict,
    required this.slotId,
    required this.scheduledDate,
    required this.scheduledStartTime,
    required this.scheduledEndTime,
    required this.status,
    required this.readinessPctAtBooking,
    this.notes,
    required this.hasActiveToken,
    this.activeTokenId,
  });

  factory AppointmentModel.fromJson(Map<String, dynamic> json) =>
      AppointmentModel(
        id: json['id'] as int,
        referenceNumber: json['reference_number'] as String? ?? '',
        preparationId: json['preparation_id'] as int?,
        serviceId: json['service_id'] as int,
        serviceName: json['service_name'] as String? ?? '',
        serviceCode: json['service_code'] as String? ?? '',
        centreId: json['centre_id'] as int,
        centreName: json['centre_name'] as String? ?? '',
        centreDistrict: json['centre_district'] as String? ?? '',
        slotId: json['slot_id'] as int,
        scheduledDate: json['scheduled_date'] as String? ?? '',
        scheduledStartTime: json['scheduled_start_time'] as String? ?? '',
        scheduledEndTime: json['scheduled_end_time'] as String? ?? '',
        status: json['status'] as String? ?? 'booked',
        readinessPctAtBooking:
            (json['readiness_pct_at_booking'] as num?)?.toDouble() ?? 0.0,
        notes: json['notes'] as String?,
        hasActiveToken: json['has_active_token'] as bool? ?? false,
        activeTokenId: json['active_token_id'] as int?,
      );
}

class QueueTokenModel {
  final int id;
  final String tokenNumber;
  final int appointmentId;
  final String appointmentReference;
  final int serviceId;
  final String serviceName;
  final String serviceCategory;
  final int centreId;
  final String centreName;
  final int queuePositionInitial;
  final int currentServingNumber;
  final int tokenSequenceNumber;
  final int peopleAhead;
  final double queueProgressPct;
  final int activeCounters;
  final double simulatedAvgServiceMins;
  final double simulatedWaitMins;
  final double mlPredictedWaitMins;
  final String mlModelVersion;
  final double mlModelMae;
  final double mlModelRmse;
  final String status;
  final String simulationNote;
  final String mlPredictionNote;

  QueueTokenModel({
    required this.id,
    required this.tokenNumber,
    required this.appointmentId,
    required this.appointmentReference,
    required this.serviceId,
    required this.serviceName,
    required this.serviceCategory,
    required this.centreId,
    required this.centreName,
    required this.queuePositionInitial,
    required this.currentServingNumber,
    required this.tokenSequenceNumber,
    required this.peopleAhead,
    required this.queueProgressPct,
    required this.activeCounters,
    required this.simulatedAvgServiceMins,
    required this.simulatedWaitMins,
    required this.mlPredictedWaitMins,
    required this.mlModelVersion,
    required this.mlModelMae,
    required this.mlModelRmse,
    required this.status,
    required this.simulationNote,
    required this.mlPredictionNote,
  });

  factory QueueTokenModel.fromJson(Map<String, dynamic> json) =>
      QueueTokenModel(
        id: json['id'] as int,
        tokenNumber: json['token_number'] as String? ?? '',
        appointmentId: json['appointment_id'] as int,
        appointmentReference: json['appointment_reference'] as String? ?? '',
        serviceId: json['service_id'] as int,
        serviceName: json['service_name'] as String? ?? '',
        serviceCategory: json['service_category'] as String? ?? '',
        centreId: json['centre_id'] as int,
        centreName: json['centre_name'] as String? ?? '',
        queuePositionInitial: json['queue_position_initial'] as int? ?? 1,
        currentServingNumber: json['current_serving_number'] as int? ?? 0,
        tokenSequenceNumber: json['token_sequence_number'] as int? ?? 0,
        peopleAhead: json['people_ahead'] as int? ?? 0,
        queueProgressPct:
            (json['queue_progress_pct'] as num?)?.toDouble() ?? 0.0,
        activeCounters: json['active_counters'] as int? ?? 3,
        simulatedAvgServiceMins:
            (json['simulated_avg_service_mins'] as num?)?.toDouble() ?? 12.0,
        simulatedWaitMins:
            (json['simulated_wait_mins'] as num?)?.toDouble() ?? 0.0,
        mlPredictedWaitMins:
            (json['ml_predicted_wait_mins'] as num?)?.toDouble() ?? 0.0,
        mlModelVersion: json['ml_model_version'] as String? ?? '',
        mlModelMae: (json['ml_model_mae'] as num?)?.toDouble() ?? 0.0,
        mlModelRmse: (json['ml_model_rmse'] as num?)?.toDouble() ?? 0.0,
        status: json['status'] as String? ?? 'waiting',
        simulationNote: json['simulation_note'] as String? ?? '',
        mlPredictionNote: json['ml_prediction_note'] as String? ?? '',
      );
}

class NotificationModel {
  final int id;
  final int? appointmentId;
  final int? queueTokenId;
  final int? preparationId;
  final String category;
  final String title;
  final String message;
  final DateTime scheduledFor;
  final DateTime? deliveredAt;
  final bool isRead;
  final bool isCancelled;
  final bool browserPushed;

  NotificationModel({
    required this.id,
    this.appointmentId,
    this.queueTokenId,
    this.preparationId,
    required this.category,
    required this.title,
    required this.message,
    required this.scheduledFor,
    this.deliveredAt,
    required this.isRead,
    required this.isCancelled,
    required this.browserPushed,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) =>
      NotificationModel(
        id: json['id'] as int,
        appointmentId: json['appointment_id'] as int?,
        queueTokenId: json['queue_token_id'] as int?,
        preparationId: json['preparation_id'] as int?,
        category: json['category'] as String? ?? 'system',
        title: json['title'] as String? ?? '',
        message: json['message'] as String? ?? '',
        scheduledFor: DateTime.tryParse(json['scheduled_for'].toString()) ??
            DateTime.now(),
        deliveredAt: json['delivered_at'] != null
            ? DateTime.tryParse(json['delivered_at'].toString())
            : null,
        isRead: json['is_read'] as bool? ?? false,
        isCancelled: json['is_cancelled'] as bool? ?? false,
        browserPushed: json['browser_pushed'] as bool? ?? false,
      );
}

class MLMetricsModel {
  final String modelName;
  final String modelVersion;
  final int trainingSamples;
  final int testSamples;
  final double mae;
  final double rmse;
  final double r2Score;
  final Map<String, double> featureImportances;
  final List<String> supportedCategories;

  MLMetricsModel({
    required this.modelName,
    required this.modelVersion,
    required this.trainingSamples,
    required this.testSamples,
    required this.mae,
    required this.rmse,
    required this.r2Score,
    required this.featureImportances,
    required this.supportedCategories,
  });

  factory MLMetricsModel.fromJson(Map<String, dynamic> json) => MLMetricsModel(
        modelName: json['model_name'] as String? ?? 'RandomForestRegressor',
        modelVersion: json['model_version'] as String? ?? '',
        trainingSamples: json['training_samples'] as int? ?? 0,
        testSamples: json['test_samples'] as int? ?? 0,
        mae: (json['mae'] as num?)?.toDouble() ?? 0.0,
        rmse: (json['rmse'] as num?)?.toDouble() ?? 0.0,
        r2Score: (json['r2_score'] as num?)?.toDouble() ?? 0.0,
        featureImportances: (json['feature_importances'] as Map? ?? {}).map(
          (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
        ),
        supportedCategories:
            List<String>.from(json['supported_categories'] ?? []),
      );
}

class DashboardModel {
  final CitizenUser user;
  final int totalServicesAvailable;
  final int ongoingPreparationsCount;
  final double averageReadinessPct;
  final int uploadedDocumentsCount;
  final List<AppointmentModel> upcomingAppointments;
  final List<PreparationModel> ongoingPreparations;
  final QueueTokenModel? activeQueueToken;
  final List<NotificationModel> recentNotifications;
  final int unreadNotificationsCount;
  final String platformDisclaimer;

  DashboardModel({
    required this.user,
    required this.totalServicesAvailable,
    required this.ongoingPreparationsCount,
    required this.averageReadinessPct,
    required this.uploadedDocumentsCount,
    required this.upcomingAppointments,
    required this.ongoingPreparations,
    this.activeQueueToken,
    required this.recentNotifications,
    required this.unreadNotificationsCount,
    required this.platformDisclaimer,
  });

  factory DashboardModel.fromJson(Map<String, dynamic> json) => DashboardModel(
        user: CitizenUser.fromJson(Map<String, dynamic>.from(json['user'])),
        totalServicesAvailable: json['total_services_available'] as int? ?? 5,
        ongoingPreparationsCount:
            json['ongoing_preparations_count'] as int? ?? 0,
        averageReadinessPct:
            (json['average_readiness_pct'] as num?)?.toDouble() ?? 0.0,
        uploadedDocumentsCount: json['uploaded_documents_count'] as int? ?? 0,
        upcomingAppointments: (json['upcoming_appointments'] as List? ?? [])
            .map((e) => AppointmentModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        ongoingPreparations: (json['ongoing_preparations'] as List? ?? [])
            .map((e) => PreparationModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        activeQueueToken: json['active_queue_token'] != null
            ? QueueTokenModel.fromJson(
                Map<String, dynamic>.from(json['active_queue_token']))
            : null,
        recentNotifications: (json['recent_notifications'] as List? ?? [])
            .map((e) => NotificationModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        unreadNotificationsCount:
            json['unread_notifications_count'] as int? ?? 0,
        platformDisclaimer: json['platform_disclaimer'] as String? ?? '',
      );
}

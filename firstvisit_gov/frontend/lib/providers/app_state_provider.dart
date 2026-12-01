import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/api_client.dart';
import '../core/browser_notifications.dart';
import '../core/constants.dart';
import '../models/models.dart';

enum NavSection {
  dashboard,
  services,
  assistant,
  documents,
  readiness,
  appointments,
  queue,
  notifications,
  profile,
}

class AppStateProvider extends ChangeNotifier {
  final ApiClient api;

  NavSection _currentSection = NavSection.dashboard;
  String _language = 'en';

  bool _loadingDashboard = false;
  DashboardModel? _dashboard;
  List<ServiceModel> _services = [];
  List<PreparationModel> _preparations = [];
  int? _selectedPreparationId;
  List<DocumentModel> _documents = [];
  List<ServiceCentreModel> _centres = [];
  List<AppointmentModel> _appointments = [];
  QueueTokenModel? _activeQueueToken;
  List<NotificationModel> _notifications = [];
  MLMetricsModel? _mlMetrics;

  WebSocketChannel? _notifWs;
  StreamSubscription? _notifSub;
  WebSocketChannel? _queueWs;
  StreamSubscription? _queueSub;
  int? _connectedQueueTokenId;
  bool _browserNotifsEnabled = true;

  AppStateProvider({required this.api});

  NavSection get currentSection => _currentSection;
  String get language => _language;
  bool get loadingDashboard => _loadingDashboard;
  DashboardModel? get dashboard => _dashboard;
  List<ServiceModel> get services => _services;
  List<PreparationModel> get preparations => _preparations;
  int? get selectedPreparationId => _selectedPreparationId;
  List<DocumentModel> get documents => _documents;
  List<ServiceCentreModel> get centres => _centres;
  List<AppointmentModel> get appointments => _appointments;
  QueueTokenModel? get activeQueueToken => _activeQueueToken;
  List<NotificationModel> get notifications => _notifications;
  MLMetricsModel? get mlMetrics => _mlMetrics;

  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead && !n.isCancelled).length;

  PreparationModel? get selectedPreparation {
    if (_preparations.isEmpty) return null;
    if (_selectedPreparationId != null) {
      for (final p in _preparations) {
        if (p.id == _selectedPreparationId) return p;
      }
    }
    return _preparations.first;
  }

  void setLanguage(String lang) {
    if (_language != lang) {
      _language = lang;
      notifyListeners();
    }
  }

  void setBrowserNotificationsEnabled(bool enabled) {
    _browserNotifsEnabled = enabled;
  }

  void navigateTo(NavSection section, {int? preparationId}) {
    _currentSection = section;
    if (preparationId != null) {
      _selectedPreparationId = preparationId;
    }
    notifyListeners();
  }

  void selectPreparation(int? prepId) {
    _selectedPreparationId = prepId;
    notifyListeners();
  }

  Future<void> bootstrapAfterLogin({
    required String preferredLanguage,
    required bool browserNotifsEnabled,
  }) async {
    _language = preferredLanguage;
    _browserNotifsEnabled = browserNotifsEnabled;
    await Future.wait([
      loadDashboard(),
      loadServices(),
      loadPreparations(),
      loadDocuments(),
      loadCentres(),
      loadAppointments(),
      loadActiveQueue(),
      loadNotifications(),
      loadMlMetrics(),
    ]);
    connectNotificationSocket();
    if (_activeQueueToken != null) {
      connectQueueSocket(_activeQueueToken!.id);
    }
  }

  Future<void> loadDashboard() async {
    _loadingDashboard = true;
    notifyListeners();
    try {
      final data = await api.get('/dashboard');
      _dashboard = DashboardModel.fromJson(Map<String, dynamic>.from(data));
      _activeQueueToken = _dashboard?.activeQueueToken;
    } catch (_) {}
    _loadingDashboard = false;
    notifyListeners();
  }

  Future<void> loadServices() async {
    try {
      final data = await api.get('/services') as List;
      _services = data
          .map((e) => ServiceModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadPreparations() async {
    try {
      final data = await api.get('/preparations') as List;
      _preparations = data
          .map((e) => PreparationModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (_preparations.isNotEmpty && _selectedPreparationId == null) {
        _selectedPreparationId = _preparations.first.id;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<PreparationModel> startServicePreparation(int serviceId) async {
    final data = await api.post('/preparations/start', body: {
      'service_id': serviceId,
      'language': _language,
    });
    final prep = PreparationModel.fromJson(Map<String, dynamic>.from(data));
    _selectedPreparationId = prep.id;
    await loadPreparations();
    await loadDashboard();
    return prep;
  }

  Future<PreparationModel> submitAssistantAnswers({
    required int preparationId,
    required List<Map<String, dynamic>> answers,
    String? freeformNote,
  }) async {
    final data = await api.post('/preparations/$preparationId/assistant', body: {
      'answers': answers,
      'freeform_note': freeformNote,
      'language': _language,
    });
    final prep = PreparationModel.fromJson(Map<String, dynamic>.from(data));
    _selectedPreparationId = prep.id;
    await Future.wait([loadPreparations(), loadDashboard(), loadNotifications()]);
    return prep;
  }

  Future<PreparationModel> updateChecklistStatus({
    required int preparationId,
    required int itemId,
    required String status,
    String? notes,
  }) async {
    final data = await api.patch(
      '/preparations/$preparationId/checklist/$itemId',
      body: {'status': status, 'notes': ?notes},
    );
    final prep = PreparationModel.fromJson(Map<String, dynamic>.from(data));
    await Future.wait([loadPreparations(), loadDashboard()]);
    return prep;
  }

  Future<void> loadDocuments() async {
    try {
      final data = await api.get('/documents') as List;
      _documents = data
          .map((e) => DocumentModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<DocumentModel> uploadDocument({
    required Uint8List bytes,
    required String filename,
    int? preparationId,
    int? requirementId,
  }) async {
    final fields = <String, String>{'run_ocr': 'true'};
    if (preparationId != null) fields['preparation_id'] = '$preparationId';
    if (requirementId != null) fields['requirement_id'] = '$requirementId';

    final data = await api.uploadMultipart(
      'POST',
      '/documents/upload',
      bytes: bytes,
      filename: filename,
      fields: fields,
    );
    final doc = DocumentModel.fromJson(Map<String, dynamic>.from(data));
    await Future.wait([loadDocuments(), loadPreparations(), loadDashboard()]);
    return doc;
  }

  Future<DocumentModel> replaceDocument({
    required int documentId,
    required Uint8List bytes,
    required String filename,
  }) async {
    final data = await api.uploadMultipart(
      'PUT',
      '/documents/$documentId/replace',
      bytes: bytes,
      filename: filename,
    );
    final doc = DocumentModel.fromJson(Map<String, dynamic>.from(data));
    await Future.wait([loadDocuments(), loadPreparations(), loadDashboard()]);
    return doc;
  }

  Future<DocumentModel> rerunOcr(int documentId) async {
    final data = await api.post('/documents/$documentId/ocr');
    final doc = DocumentModel.fromJson(Map<String, dynamic>.from(data));
    await Future.wait([loadDocuments(), loadPreparations(), loadDashboard()]);
    return doc;
  }

  Future<void> deleteDocument(int documentId) async {
    await api.delete('/documents/$documentId');
    await Future.wait([loadDocuments(), loadPreparations(), loadDashboard()]);
  }

  Future<void> loadCentres() async {
    try {
      final data = await api.get('/services/centres') as List;
      _centres = data
          .map((e) => ServiceCentreModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<List<AppointmentSlotModel>> fetchSlots({
    required int serviceId,
    required int centreId,
    String? slotDate,
  }) async {
    final data = await api.get('/appointments/slots', query: {
      'service_id': serviceId,
      'centre_id': centreId,
      'slot_date': ?slotDate,
    }) as List;
    return data
        .map((e) => AppointmentSlotModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> loadAppointments() async {
    try {
      final data = await api.get('/appointments') as List;
      _appointments = data
          .map((e) => AppointmentModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<AppointmentModel> bookAppointment({
    required int serviceId,
    required int centreId,
    required int slotId,
    int? preparationId,
    String? notes,
  }) async {
    final data = await api.post('/appointments', body: {
      'service_id': serviceId,
      'centre_id': centreId,
      'slot_id': slotId,
      'preparation_id': ?preparationId,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
    final appt = AppointmentModel.fromJson(Map<String, dynamic>.from(data));
    await Future.wait([
      loadAppointments(),
      loadPreparations(),
      loadNotifications(),
      loadDashboard(),
    ]);
    return appt;
  }

  Future<AppointmentModel> rescheduleAppointment({
    required int appointmentId,
    required int newSlotId,
    int? newCentreId,
  }) async {
    final data = await api.put('/appointments/$appointmentId/reschedule', body: {
      'new_slot_id': newSlotId,
      'new_centre_id': ?newCentreId,
    });
    final appt = AppointmentModel.fromJson(Map<String, dynamic>.from(data));
    await Future.wait([loadAppointments(), loadNotifications(), loadDashboard()]);
    return appt;
  }

  Future<void> cancelAppointment(int appointmentId) async {
    await api.post('/appointments/$appointmentId/cancel');
    await Future.wait([loadAppointments(), loadNotifications(), loadDashboard()]);
  }

  Future<void> loadActiveQueue() async {
    try {
      final data = await api.get('/queue/active');
      if (data != null && data is Map) {
        _activeQueueToken =
            QueueTokenModel.fromJson(Map<String, dynamic>.from(data));
        connectQueueSocket(_activeQueueToken!.id);
      } else {
        _activeQueueToken = null;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<QueueTokenModel> checkInAppointment(int appointmentId) async {
    final data = await api.post('/queue/check-in', body: {
      'appointment_id': appointmentId,
    });
    final token = QueueTokenModel.fromJson(Map<String, dynamic>.from(data));
    _activeQueueToken = token;
    connectQueueSocket(token.id);
    await Future.wait([loadAppointments(), loadNotifications(), loadDashboard()]);
    notifyListeners();
    return token;
  }

  Future<QueueTokenModel> simulateNextQueueStep(int tokenId) async {
    final data = await api.post('/queue/$tokenId/simulate-step');
    final token = QueueTokenModel.fromJson(Map<String, dynamic>.from(data));
    _activeQueueToken = token.status == 'completed' ? null : token;
    await Future.wait([loadNotifications(), loadDashboard(), loadAppointments()]);
    notifyListeners();
    return token;
  }

  Future<void> loadNotifications({bool includeScheduled = true}) async {
    try {
      final data = await api.get('/notifications', query: {
        'include_scheduled': includeScheduled,
      }) as List;
      _notifications = data
          .map((e) => NotificationModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markNotificationRead(int id) async {
    await api.patch('/notifications/$id/read');
    await Future.wait([loadNotifications(), loadDashboard()]);
  }

  Future<void> markAllNotificationsRead() async {
    await api.post('/notifications/mark-all-read');
    await Future.wait([loadNotifications(), loadDashboard()]);
  }

  Future<void> triggerNotificationSweep() async {
    await api.post('/notifications/run-sweep');
    await Future.wait([loadNotifications(), loadDashboard()]);
  }

  Future<void> loadMlMetrics() async {
    try {
      final data = await api.get('/ml/metrics');
      _mlMetrics = MLMetricsModel.fromJson(Map<String, dynamic>.from(data));
      notifyListeners();
    } catch (_) {}
  }

  Future<Map<String, dynamic>> predictWaitTime({
    required String serviceCategory,
    required int timeOfDayHour,
    required int dayOfWeek,
    required int peopleWaiting,
    required int activeCounters,
    required double avgServiceDurationMins,
  }) async {
    final data = await api.post('/ml/predict-wait-time', body: {
      'service_category': serviceCategory,
      'time_of_day_hour': timeOfDayHour,
      'day_of_week': dayOfWeek,
      'people_waiting': peopleWaiting,
      'active_counters': activeCounters,
      'avg_service_duration_mins': avgServiceDurationMins,
    });
    return Map<String, dynamic>.from(data);
  }

  void connectNotificationSocket() {
    final jwt = api.token;
    if (jwt == null || jwt.isEmpty) return;
    _notifSub?.cancel();
    _notifWs?.sink.close();
    try {
      final uri = Uri.parse('${AppConstants.wsBaseUrl}/ws/notifications?token=$jwt');
      _notifWs = WebSocketChannel.connect(uri);
      _notifSub = _notifWs!.stream.listen((raw) {
        try {
          final parsed = jsonDecode(raw.toString()) as Map<String, dynamic>;
          if (parsed['event'] == 'notification' && parsed['data'] is Map) {
            final notif = NotificationModel.fromJson(
              Map<String, dynamic>.from(parsed['data']),
            );
            _notifications.removeWhere((n) => n.id == notif.id);
            _notifications.insert(0, notif);
            if (_browserNotifsEnabled) {
              BrowserUtils.showBrowserNotification(notif.title, notif.message);
            }
            notifyListeners();
          }
        } catch (_) {}
      }, onError: (_) {});
    } catch (_) {}
  }

  void connectQueueSocket(int tokenId) {
    final jwt = api.token;
    if (jwt == null || jwt.isEmpty) return;
    if (_connectedQueueTokenId == tokenId && _queueWs != null) return;

    _queueSub?.cancel();
    _queueWs?.sink.close();
    _connectedQueueTokenId = tokenId;
    try {
      final uri = Uri.parse('${AppConstants.wsBaseUrl}/ws/queue/$tokenId?token=$jwt');
      _queueWs = WebSocketChannel.connect(uri);
      _queueSub = _queueWs!.stream.listen((raw) {
        try {
          final parsed = jsonDecode(raw.toString()) as Map<String, dynamic>;
          if (parsed['event'] == 'queue_update' && parsed['data'] is Map) {
            final updated = QueueTokenModel.fromJson(
              Map<String, dynamic>.from(parsed['data']),
            );
            _activeQueueToken = updated.status == 'completed' ? null : updated;
            notifyListeners();
          }
        } catch (_) {}
      }, onError: (_) {});
    } catch (_) {}
  }

  void resetOnLogout() {
    _notifSub?.cancel();
    _notifWs?.sink.close();
    _queueSub?.cancel();
    _queueWs?.sink.close();
    _connectedQueueTokenId = null;
    _dashboard = null;
    _preparations = [];
    _selectedPreparationId = null;
    _documents = [];
    _appointments = [];
    _activeQueueToken = null;
    _notifications = [];
    _currentSection = NavSection.dashboard;
    notifyListeners();
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    _notifWs?.sink.close();
    _queueSub?.cancel();
    _queueWs?.sink.close();
    super.dispose();
  }
}

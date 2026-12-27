import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/app_notification.dart';
import '../models/claim_request.dart';
import '../models/credit_request.dart';
import '../models/draw.dart';
import '../models/ekub.dart';
import '../models/instalment.dart';
import '../models/payment_submission.dart';
import '../models/payout.dart';
import '../models/user.dart';

final ekubRepositoryProvider = Provider<EkubRepository>((ref) {
  return EkubRepository(ref.watch(dioProvider));
});

class EkubRepository {
  EkubRepository(this._dio);

  final Dio _dio;

  List<dynamic> _extractList(dynamic data) {
    if (data is List) return data;
    if (data is Map<String, dynamic> && data['data'] is List) {
      return data['data'] as List;
    }
    return const [];
  }

  // ---- Auth & App Version ----
  Future<Map<String, dynamic>> fetchAppVersions() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/app-version');
        return (res.data?['data'] as Map<String, dynamic>?) ?? {};
      });

  Future<({String token, AppUser user})> login(String phone, String pin) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>('/auth/login', data: {
          'phone_number': phone,
          'pin': pin,
          'device_name': 'ekub-android',
        });
        final data = res.data!['data'] as Map<String, dynamic>;
        return (
          token: data['token'].toString(),
          user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
        );
      });

  Future<AppUser> fetchMe() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/auth/me');
        return AppUser.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  Future<void> changePin(String currentPin, String newPin) => guardApi(() async {
        await _dio.post('/auth/change-pin', data: {
          'current_pin': currentPin,
          'new_pin': newPin,
        });
      });

  Future<void> logout() => guardApi(() async {
        await _dio.post('/auth/logout');
      });

  Future<void> updateFcmToken(String? fcmToken) => guardApi(() async {
        await _dio.put('/auth/fcm-token', data: {'fcm_token': fcmToken});
      });

  // ---- Notifications ----
  Future<List<AppNotification>> fetchNotifications() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/notifications');
        return _extractList(res.data?['data'])
            .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
            .toList();
      });

  Future<void> markNotificationRead(int id) => guardApi(() async {
        await _dio.patch('/notifications/$id/read');
      });

  // ---- Collector: Dashboard & Reports ----
  Future<Map<String, dynamic>> fetchCollectorDashboard() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/reports/dashboard');
        return (res.data?['data'] as Map<String, dynamic>?) ?? {};
      });

  Future<List<Map<String, dynamic>>> fetchPaymentMatrix(int ekubId, int round) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/collector/reports/ekubs/$ekubId/payment-matrix',
          queryParameters: {'round': round},
        );
        return _extractList(res.data?['data']).cast<Map<String, dynamic>>();
      });

  Future<List<Draw>> fetchDrawHistory(int ekubId) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/reports/ekubs/$ekubId/draw-history');
        return _extractList(res.data?['data']).map((e) => Draw.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<List<ClaimRequest>> fetchReservedPositions(int ekubId) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/reports/ekubs/$ekubId/reserved-positions');
        return _extractList(res.data?['data']).map((e) => ClaimRequest.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<List<ClaimRequest>> fetchExceptionDecisions(int ekubId) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/reports/ekubs/$ekubId/exception-decisions');
        return _extractList(res.data?['data']).map((e) => ClaimRequest.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<List<Instalment>> fetchOverdueInstalments() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/reports/overdue');
        return _extractList(res.data?['data']).map((e) => Instalment.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<void> sendOverdueReminders(int ekubId) => guardApi(() async {
        await _dio.post('/collector/ekubs/$ekubId/remind-overdue');
      });

  Future<List<Map<String, dynamic>>> fetchCreditLedger() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/reports/credit-ledger');
        return _extractList(res.data?['data']).cast<Map<String, dynamic>>();
      });

  // ---- Collector: Members ----
  Future<List<AppUser>> searchMembers({String? search}) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/collector/members',
          queryParameters: search != null && search.trim().length >= 2 ? {'search': search.trim()} : null,
        );
        return _extractList(res.data?['data']).map((e) => AppUser.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<AppUser> createMember(Map<String, dynamic> payload) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>('/collector/members', data: payload);
        return AppUser.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  Future<AppUser> updateMember(int memberId, Map<String, dynamic> payload) => guardApi(() async {
        final res = await _dio.patch<Map<String, dynamic>>('/collector/members/$memberId', data: payload);
        return AppUser.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  Future<void> assignMembers(int ekubId, List<int> userIds) => guardApi(() async {
        await _dio.post('/collector/ekubs/$ekubId/members', data: {'user_ids': userIds});
      });

  // ---- Collector: Ekubs ----
  Future<List<Ekub>> fetchCollectorEkubs() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/ekubs');
        return _extractList(res.data?['data']).map((e) => Ekub.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<Ekub> fetchCollectorEkubDetail(int ekubId) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/ekubs/$ekubId');
        return Ekub.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  Future<Ekub> createEkub(Map<String, dynamic> payload) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>('/collector/ekubs', data: payload);
        return Ekub.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  Future<void> deleteDraftEkub(int ekubId) => guardApi(() async {
        await _dio.delete('/collector/ekubs/$ekubId');
      });

  Future<Ekub> activateEkub(int ekubId) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>('/collector/ekubs/$ekubId/activate');
        return Ekub.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  Future<Ekub> updateEkub(int ekubId, Map<String, dynamic> payload) => guardApi(() async {
        final res = await _dio.patch<Map<String, dynamic>>('/collector/ekubs/$ekubId', data: payload);
        return Ekub.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  Future<Ekub> deactivateEkub(int ekubId) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>('/collector/ekubs/$ekubId/deactivate');
        return Ekub.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  Future<Ekub> reactivateEkub(int ekubId) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>('/collector/ekubs/$ekubId/reactivate');
        return Ekub.fromJson(res.data!['data'] as Map<String, dynamic>);
      });

  // ---- Collector: Payments ----
  Future<List<PaymentSubmission>> fetchPaymentQueue(int ekubId) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/ekubs/$ekubId/payment-submissions');
        return _extractList(res.data?['data']).map((e) => PaymentSubmission.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<void> approvePayment(int submissionId) => guardApi(() async {
        await _dio.post('/collector/payments/$submissionId/approve');
      });

  Future<void> rejectPayment(int submissionId, String reason) => guardApi(() async {
        await _dio.post('/collector/payments/$submissionId/reject', data: {'reason': reason});
      });

  Future<void> recordCashPayment(int instalmentId, {String? reference}) => guardApi(() async {
        await _dio.post('/collector/instalments/$instalmentId/cash', data: {
          if (reference != null && reference.isNotEmpty) 'transaction_ref': reference,
        });
      });

  // ---- Collector: Draws ----
  Future<Map<String, dynamic>> fetchDrawRoundStatus(int ekubId, int round) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/collector/ekubs/$ekubId/draw-rounds/$round');
        return (res.data?['data'] as Map<String, dynamic>?) ?? {};
      });

  Future<void> approveAutomaticDraw(int ekubId, int round, {bool overrideUnpaid = false}) => guardApi(() async {
        await _dio.post('/collector/ekubs/$ekubId/draw-rounds/$round/approve-automatic', data: {
          'override_unpaid': overrideUnpaid,
        });
      });

  Future<void> runManualDraw(int ekubId, int round, {required int winnerUserId, bool overrideUnpaid = false, String? notes}) =>
      guardApi(() async {
        await _dio.post('/collector/ekubs/$ekubId/draw-rounds/$round/run-manual', data: {
          'winner_user_id': winnerUserId,
          'override_unpaid': overrideUnpaid,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        });
      });

  // ---- Collector: Claim Requests ----
  Future<List<ClaimRequest>> fetchCollectorClaimRequests({String? status}) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/collector/claim-requests',
          queryParameters: status != null ? {'status': status} : null,
        );
        return _extractList(res.data?['data']).map((e) => ClaimRequest.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<void> decideClaimRequest(int id, {required String decision, String? reason, String? resolutionMethod}) =>
      guardApi(() async {
        await _dio.post('/collector/claim-requests/$id/decision', data: {
          'decision': decision,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
          if (resolutionMethod != null) 'resolution_method': resolutionMethod,
        });
      });

  Future<void> runDisputedClaimDraw(int id, {required String drawMethod, bool overrideUnpaid = false, int? winnerUserId, String? notes}) =>
      guardApi(() async {
        await _dio.post('/collector/claim-requests/$id/run-draw', data: {
          'draw_method': drawMethod,
          'override_unpaid': overrideUnpaid,
          if (winnerUserId != null) 'winner_user_id': winnerUserId,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        });
      });

  // ---- Collector: Credit & Payouts ----
  Future<List<CreditRequest>> fetchCollectorCreditRequests({String? status}) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/collector/credit-requests',
          queryParameters: status != null ? {'status': status} : null,
        );
        return _extractList(res.data?['data']).map((e) => CreditRequest.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<void> collectorCreateCreditRequest(int ekubId, int memberUserId, {String? note}) => guardApi(() async {
        await _dio.post('/collector/ekubs/$ekubId/credit-requests', data: {
          'member_user_id': memberUserId,
          if (note != null && note.isNotEmpty) 'note': note,
        });
      });

  Future<void> decideCreditRequest(int id, {required String decision, String? reason}) => guardApi(() async {
        await _dio.post('/collector/credit-requests/$id/decision', data: {
          'decision': decision,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
        });
      });

  Future<List<Payout>> fetchCollectorPayouts({String? status}) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/collector/reports/payouts',
          queryParameters: status != null ? {'status': status} : null,
        );
        return _extractList(res.data?['data']).map((e) => Payout.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<void> recordPayout({
    required int membershipId,
    required String payoutType,
    required String amount,
    required String paidAt,
    String? paymentMethod,
    String? transactionRef,
    int? drawId,
    int? creditRequestId,
    required File slipFile,
  }) =>
      guardApi(() async {
        final form = FormData.fromMap({
          'payout_type': payoutType,
          'amount': amount,
          'paid_at': paidAt,
          if (paymentMethod != null && paymentMethod.isNotEmpty) 'payment_method': paymentMethod,
          if (transactionRef != null && transactionRef.isNotEmpty) 'transaction_ref': transactionRef,
          if (drawId != null) 'draw_id': drawId,
          if (creditRequestId != null) 'credit_request_id': creditRequestId,
          'slip': await MultipartFile.fromFile(slipFile.path),
        });
        await _dio.post('/collector/memberships/$membershipId/payouts', data: form);
      });

  Future<void> resolvePayout(int payoutId, String resolution) => guardApi(() async {
        await _dio.post('/collector/payouts/$payoutId/resolve', data: {'resolution': resolution});
      });

  Future<void> correctPayout({
    required int payoutId,
    required String resolution,
    required String amount,
    required String paidAt,
    String? paymentMethod,
    String? transactionRef,
    required File slipFile,
  }) =>
      guardApi(() async {
        final form = FormData.fromMap({
          'resolution': resolution,
          'amount': amount,
          'paid_at': paidAt,
          if (paymentMethod != null && paymentMethod.isNotEmpty) 'payment_method': paymentMethod,
          if (transactionRef != null && transactionRef.isNotEmpty) 'transaction_ref': transactionRef,
          'slip': await MultipartFile.fromFile(slipFile.path),
        });
        await _dio.post('/collector/payouts/$payoutId/correct', data: form);
      });

  // ---- Member Endpoints ----
  Future<List<Map<String, dynamic>>> fetchMemberDashboard() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/member/dashboard');
        return _extractList(res.data?['data']).cast<Map<String, dynamic>>();
      });

  Future<Map<String, dynamic>> fetchMemberEkubDetail(int ekubId) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/member/ekubs/$ekubId');
        return (res.data?['data'] as Map<String, dynamic>?) ?? {};
      });

  Future<void> submitPayment({
    required int instalmentId,
    required String amount,
    required String paymentMethod,
    String? transactionRef,
    File? receiptFile,
  }) =>
      guardApi(() async {
        final form = FormData.fromMap({
          'submitted_amount': amount,
          'payment_method': paymentMethod,
          if (transactionRef != null && transactionRef.isNotEmpty) 'transaction_ref': transactionRef,
          if (receiptFile != null) 'receipt': await MultipartFile.fromFile(receiptFile.path),
        });
        await _dio.post('/member/instalments/$instalmentId/submit', data: form);
      });

  Future<List<PaymentSubmission>> fetchMemberPayments({int? ekubId}) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/member/payments',
          queryParameters: ekubId != null ? {'ekub_id': ekubId} : null,
        );
        return _extractList(res.data?['data']).map((e) => PaymentSubmission.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<({List<ClaimRequest> myRequests, List<ClaimRequest> openProposals})> fetchMemberClaims() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/member/claim-requests');
        final data = res.data?['data'] as Map<String, dynamic>? ?? {};
        return (
          myRequests: _extractList(data['my_requests']).map((e) => ClaimRequest.fromJson(e as Map<String, dynamic>)).toList(),
          openProposals: _extractList(data['open_proposals']).map((e) => ClaimRequest.fromJson(e as Map<String, dynamic>)).toList(),
        );
      });

  Future<Map<String, dynamic>> fetchClaimOptions(int ekubId) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/member/ekubs/$ekubId/claim-options');
        return (res.data?['data'] as Map<String, dynamic>?) ?? {};
      });

  Future<void> submitClaimRequest(int ekubId, {required String requestType, int? requestedRound, String? note}) =>
      guardApi(() async {
        await _dio.post('/member/ekubs/$ekubId/claim-requests', data: {
          'request_type': requestType,
          if (requestedRound != null) 'requested_round': requestedRound,
          if (note != null && note.isNotEmpty) 'note': note,
        });
      });

  Future<void> respondToClaimProposal(int claimRequestId, {required String response, String? comment}) =>
      guardApi(() async {
        await _dio.post('/member/claim-requests/$claimRequestId/response', data: {
          'response': response,
          if (comment != null && comment.isNotEmpty) 'comment': comment,
        });
      });

  Future<List<CreditRequest>> fetchMemberCreditRequests() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/member/credit-requests');
        return _extractList(res.data?['data']).map((e) => CreditRequest.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<void> memberRequestCredit(int ekubId, {String? note}) => guardApi(() async {
        await _dio.post('/member/ekubs/$ekubId/credit-requests', data: {
          if (note != null && note.isNotEmpty) 'note': note,
        });
      });

  Future<void> memberApproveCreditRequest(int creditRequestId) => guardApi(() async {
        await _dio.post('/member/credit-requests/$creditRequestId/approve');
      });

  Future<void> confirmPayout(int payoutId) => guardApi(() async {
        await _dio.post('/member/payouts/$payoutId/confirm');
      });

  Future<void> disputePayout(int payoutId, String reason) => guardApi(() async {
        await _dio.post('/member/payouts/$payoutId/dispute', data: {'reason': reason});
      });
}

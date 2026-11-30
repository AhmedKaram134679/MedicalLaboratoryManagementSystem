import 'package:flutter/material.dart';
import 'package:lab_managment_system/utils/service_localization.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import '../../providers/app_provider.dart';
import 'package:lab_managment_system/core/localization/app_localizations.dart';
import '../../services/app_log.dart';
import '../../services/user_service.dart';
import '../../services/patient_service.dart';
import '../../services/audit_service.dart';
import '../../utils/clinical_utils.dart';
import 'package:intl/intl.dart';

AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));

class AdminRequestsScreen extends StatefulWidget {
  const AdminRequestsScreen({super.key});

  /// Safely extracts structured request details from JSON or legacy fallback strings.
  static Map<String, dynamic> parseDetails(String? detailsStr) {
    if (detailsStr == null || detailsStr.trim().isEmpty) {
      return {};
    }
    final trimmed = detailsStr.trim();
    // 1. Try structured JSON decoding first
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        } else if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (e) {
        // Documented fallback: parse legacy key-value format when JSON decoding fails
        AppLog.warning('[AdminRequestsScreen.parseDetails] Malformed JSON in details, falling back to legacy parser: $e');
      }
    }

    // 2. Fallback to parsing legacy key-value formatted strings (e.g. 'patient_test_id:42 - test:CBC')
    final result = <String, dynamic>{};
    final ptIdMatch = RegExp(r'patient_test_id:(\d+)').firstMatch(trimmed);
    if (ptIdMatch != null) {
      result['patient_test_id'] = int.tryParse(ptIdMatch.group(1)!);
    }
    final testMatch = RegExp(r'test:([^\-|}]+)').firstMatch(trimmed);
    if (testMatch != null) {
      result['test_name'] = testMatch.group(1)!.trim();
    }
    return result;
  }

  /// Rejects an administrative request with a mandatory rejection reason and records audit tracking.
  static Future<void> rejectRequest({
    required int requestId,
    required String reason,
    required String performedByUsername,
    int? performedByUserId,
    String? requestType,
    String? targetUsername,
    UserService? userService,
    AuditService? auditService,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError(ServiceErrorCode.rejectionReasonRequired);
    }

    final uService = userService ?? UserService();
    final aService = auditService ?? AuditService();

    // 1. Update the request status and details in SQLite
    await uService.updateRequestStatus(
      requestId,
      'Rejected',
      userName: performedByUsername,
      userId: performedByUserId,
      rejectionReason: cleanReason,
    );

    // 2. Explicit audit logging tracking the rejection action and reason
    final reqTypeStr = requestType ?? 'Request';

    await aService.logAction(
      action: AuditActionCode.adminRequestRejected,
      actionCode: AuditActionCode.adminRequestRejected,
      params: {
        'requestId': requestId,
        'requestType': reqTypeStr,
        if (targetUsername != null && targetUsername.isNotEmpty)
          'targetUsername': targetUsername,
        'reason': cleanReason,
      },
      dataType: 'AdminRequests',
      userName: performedByUsername,
    );
  }

  @override
  State<AdminRequestsScreen> createState() => _AdminRequestsScreenState();
}

class _AdminRequestsScreenState extends State<AdminRequestsScreen> {
  final UserService _userService = UserService();
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    try {
      final requests = await _userService.getPendingRequests();
      if (!mounted) return;
      setState(() => _requests = requests);
    } catch (e) {
      if (!mounted) return;
      final loc = AppLocalizations.of(context);
      final errorMsg = loc != null ? loc.errorLoadingRequests(e.toString()) : 'Error loading requests: $e';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorMsg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleApprove(Map<String, dynamic> request) async {
    final activeUser = Provider.of<AppProvider>(context, listen: false).currentUser?.username ?? 'Admin';
    if (request['request_type'] == 'Password Recovery') {
      _showResetPasswordDialog(request);
    } else if (request['request_type'] == 'Account Unlock') {
      final targetUsername = request['username'] as String? ?? '';
      await UserService.clearLockout(targetUsername, performedByUsername: activeUser);
      await _userService.updateRequestStatus(request['id'], 'Approved', userName: activeUser);
      if (!mounted) return;
      _loadRequests();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_l10n(context).accountUnlockedSuccess(targetUsername)),
          backgroundColor: Theme.of(context).colorScheme.secondary,
        ),
      );
    } else if (request['request_type'] == 'Unapprove Test') {
      final details = AdminRequestsScreen.parseDetails(request['details'] as String?);
      final ptId = details['patient_test_id'] as int?;
      if (ptId != null) {
        await PatientService().updateTestStatus(ptId, 'Completed', userName: activeUser);
      }
      await _userService.updateRequestStatus(request['id'], 'Approved', userName: activeUser);
      if (!mounted) return;
      _loadRequests();
    } else {
      await _userService.updateRequestStatus(request['id'], 'Approved', userName: activeUser);
      if (!mounted) return;
      _loadRequests();
    }
  }

  Future<void> _handleReject(int requestId, {String? reason, Map<String, dynamic>? request}) async {
    final activeUser = Provider.of<AppProvider>(context, listen: false).currentUser?.username ?? 'Admin';
    final activeUserId = Provider.of<AppProvider>(context, listen: false).currentUser?.id;

    if (reason == null || reason.trim().isEmpty) {
      final req = request ?? _requests.firstWhere(
        (r) => r['id'] == requestId,
        orElse: () => {'id': requestId, 'request_type': 'Request', 'username': ''},
      );
      _showRejectDialog(req);
      return;
    }

    await AdminRequestsScreen.rejectRequest(
      requestId: requestId,
      reason: reason,
      performedByUsername: activeUser,
      performedByUserId: activeUserId,
      requestType: request?['request_type'],
      targetUsername: request?['username'],
      userService: _userService,
    );

    if (!mounted) return;
    _loadRequests();
  }

  void _showRejectDialog(Map<String, dynamic> request) {
    final l10n = AppLocalizations.of(context);
    final reasonController = TextEditingController();
    String? validationError;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogContextInternal, setDialogState) {
          final displayType = l10n != null
              ? _formatRequestType(request['request_type'], l10n)
              : (request['request_type'] ?? 'Request');
          final targetUser = request['username'] ?? '';
          final requestId = request['id'] as int;

          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.cancel_outlined, color: Theme.of(context).colorScheme.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _l10n(context).rejectRequestTitle(displayType),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _l10n(context).enterRejectionReasonPrompt(targetUser),
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: _l10n(context).rejectionReasonLabel,
                      hintText: _l10n(context).rejectionReasonHint,
                      errorText: validationError,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (val) {
                      if (validationError != null && val.trim().isNotEmpty) {
                        setDialogState(() => validationError = null);
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text(_l10n(context).cancel),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                ),
                onPressed: () async {
                  final reason = reasonController.text.trim();
                  if (reason.isEmpty) {
                    setDialogState(() {
                      validationError = _l10n(context).rejectionReasonRequired;
                    });
                    return;
                  }

                  try {
                    await _handleReject(requestId, reason: reason, request: request);

                    if (dialogCtx.mounted) {
                      Navigator.of(dialogCtx).pop();
                    }
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(_l10n(context).requestRejectedSuccess(requestId)),
                        backgroundColor: Theme.of(context).colorScheme.tertiary,
                      ),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          _l10n(context).rejectRequestError(
                            ServiceLocalization.translateError(e, l10n: _l10n(context)),
                          ),
                        ),
                        backgroundColor: Theme.of(context).colorScheme.error,
                      ),
                    );
                  }
                },
                child: Text(_l10n(context).confirmRejectionAction),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      reasonController.dispose();
    });
  }

  void _showResetPasswordDialog(Map<String, dynamic> request) {
    final l10n = AppLocalizations.of(context)!;
    final passwordController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.resetPasswordFor(request['username'] ?? '')),
        content: TextField(
          controller: passwordController,
          decoration: InputDecoration(
            labelText: l10n.newPassword,
            border: const OutlineInputBorder(),
          ),
          obscureText: true,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
            },
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              if (passwordController.text.isNotEmpty) {
                  final newPass = passwordController.text;
                  final complexityError = ClinicalUtils.validatePasswordComplexity(
                    newPass,
                    l10n: _l10n(context),
                  );
                  if (complexityError != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(complexityError)),
                    );
                    return;
                  }

                  try {
                    final activeUser = Provider.of<AppProvider>(context, listen: false).currentUser?.username ?? 'Admin';
                    await _userService.resetUserPassword(
                      request['username'],
                      newPass,
                      performedByUsername: activeUser,
                    );
                    await _userService.updateRequestStatus(
                      request['id'],
                      'Approved',
                      userName: activeUser,
                    );
                    if (dialogCtx.mounted) {
                      Navigator.of(dialogCtx).pop();
                    }
                    if (!mounted) return;
                    _loadRequests();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.passwordResetSuccess)),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ServiceLocalization.translateError(e, l10n: _l10n(context))),
                        backgroundColor: Theme.of(context).colorScheme.error,
                      ),
                    );
                  }
              }
            },
            child: Text(l10n.resetAndApprove),
          ),
        ],
      ),
    ).whenComplete(() {
      passwordController.dispose();
    });
  }

  String _formatRequestType(String? rawType, AppLocalizations l10n) {
    if (rawType == 'Password Recovery') {
      return l10n.passwordRecovery;
    } else if (rawType == 'Account Unlock') {
      return _l10n(context).unlockAccountRequestType;
    } else if (rawType == 'Unapprove Test') {
      return l10n.unapproveTest;
    }
    return rawType ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.adminRequests),
        actions: [
          IconButton(onPressed: _loadRequests, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _requests.isEmpty
          ? Center(
              child: Text(
                l10n.noPendingRequests,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _requests.length,
              itemBuilder: (context, index) {
                final req = _requests[index];
                final date = DateTime.parse(req['created_at']);
                final isPasswordRecovery = req['request_type'] == 'Password Recovery';
                final isAccountUnlock = req['request_type'] == 'Account Unlock';
                final displayType = _formatRequestType(req['request_type'], l10n);

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isAccountUnlock
                          ? Theme.of(context).colorScheme.secondary.withValues(alpha: 0.2)
                          : isPasswordRecovery
                          ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.2)
                          : theme.colorScheme.primary.withValues(alpha: 0.15),
                      child: Icon(
                        isAccountUnlock
                            ? Icons.lock_open
                            : isPasswordRecovery
                            ? Icons.lock_outlined
                            : Icons.edit_note,
                        color: isAccountUnlock
                            ? Theme.of(context).colorScheme.secondary
                            : isPasswordRecovery
                            ? Theme.of(context).colorScheme.tertiary
                            : theme.colorScheme.primary,
                      ),
                    ),
                    title: Text(
                      '$displayType - ${req['username']}',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      l10n.requestedOn(DateFormat('yyyy-MM-dd HH:mm').format(date)),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(Icons.check, color: Theme.of(context).colorScheme.secondary),
                          onPressed: () => _handleApprove(req),
                          tooltip: l10n.approve,
                        ),
                        IconButton(
                          icon: Icon(Icons.close, color: Theme.of(context).colorScheme.error),
                          onPressed: () => _handleReject(req['id'], request: req),
                          tooltip: l10n.reject,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}


import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/screens/call/outgoing_call_screen.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/call_service.dart';

/// Recent call history (caller or callee == me), newest first.
class CallsTab extends StatelessWidget {
  const CallsTab({super.key});

  Future<List<_CallEntry>> _load(String uid) async {
    try {
      final db = FirebaseFirestore.instance;
      final out = await db
          .collection('calls')
          .where('callerId', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .limit(30)
          .get();
      final inc = await db
          .collection('calls')
          .where('calleeId', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .limit(30)
          .get();
      final entries = <_CallEntry>[
        for (final d in out.docs) _CallEntry.fromDoc(d, uid),
        for (final d in inc.docs) _CallEntry.fromDoc(d, uid),
      ];
      entries.sort((a, b) => b.at.compareTo(a.at));
      return entries.take(30).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = AuthService.currentUid;
    if (uid == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return FutureBuilder<List<_CallEntry>>(
      future: _load(uid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final calls = snap.data ?? [];
        if (calls.isEmpty) {
          return const Center(child: Text(S.noCalls));
        }
        return ListView.builder(
          itemCount: calls.length,
          itemBuilder: (_, i) {
            final c = calls[i];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: c.missed
                    ? Colors.red.withValues(alpha: 0.15)
                    : Colors.green.withValues(alpha: 0.15),
                child: Icon(
                  c.missed
                      ? Icons.call_missed
                      : c.outgoing
                          ? Icons.call_made
                          : Icons.call_received,
                  color: c.missed ? Colors.red : Colors.green,
                ),
              ),
              title: Text(c.peerName),
              subtitle: Text(
                '${c.missed ? S.missed : c.outgoing ? S.outgoing : S.incoming}'
                ' · ${_fmtDate(c.at)}',
                style: TextStyle(
                    color: c.missed ? Colors.red : null),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.call, color: Colors.green),
                onPressed: () => _callBack(context, c),
              ),
              onTap: () => _callBack(context, c),
            );
          },
        );
      },
    );
  }

  String _fmtDate(DateTime at) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    if (today.difference(day).inDays == 0) {
      return DateFormat.Hm().format(at);
    }
    return DateFormat('d MMM, h:mm a').format(at);
  }

  Future<void> _callBack(BuildContext context, _CallEntry c) async {
    final err = await CallService.startCall(
      calleeId: c.peerUid,
      calleeName: c.peerName,
    );
    if (!context.mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${S.callFailed}: $err')),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
          builder: (_) => const OutgoingCallScreen()),
    );
  }
}

class _CallEntry {
  _CallEntry({
    required this.peerUid,
    required this.peerName,
    required this.outgoing,
    required this.missed,
    required this.at,
  });

  final String peerUid;
  final String peerName;
  final bool outgoing;
  final bool missed;
  final DateTime at;

  factory _CallEntry.fromDoc(
      DocumentSnapshot<Map<String, dynamic>> d, String uid) {
    final m = d.data() ?? {};
    final callerId = (m['callerId'] as String?) ?? '';
    final outgoing = callerId == uid;
    final peerUid =
        outgoing ? (m['calleeId'] as String? ?? '') : callerId;
    final peerName = outgoing
        ? (m['calleeName'] as String? ?? peerUid)
        : (m['callerName'] as String? ?? peerUid);
    final status = (m['status'] as String?) ?? '';
    final missed = !outgoing && (status == 'missed' || status == 'declined');
    DateTime at = DateTime.now();
    final ts = m['createdAt'];
    if (ts is Timestamp) at = ts.toDate();
    return _CallEntry(
      peerUid: peerUid,
      peerName: peerName.isEmpty ? peerUid : peerName,
      outgoing: outgoing,
      missed: missed,
      at: at,
    );
  }
}

// Voice-call signaling over Firestore + audio-only WebRTC.
//
// Signaling model (see CONTRACTS.md):
//   calls/{callId} {callerId, calleeId, callerName, status, offer, answer, createdAt, endedAt?}
//   calls/{callId}/callerCandidates + calleeCandidates {candidate, sdpMid, sdpMLineIndex}
//
// All public methods are safe to call from anywhere and never throw:
// failures move [state] to [CallState.ended] (then back to idle) and are
// logged with debugPrint.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../l10n/strings.dart';
import 'auth_service.dart';

enum CallState { idle, outgoingRinging, incomingRinging, active, ended }

class CallService {
  CallService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static ValueNotifier<CallState> state = ValueNotifier<CallState>(CallState.idle);
  static ValueNotifier<bool> muted = ValueNotifier<bool>(false);
  static ValueNotifier<bool> speakerOn = ValueNotifier<bool>(false);
  static ValueNotifier<Duration> elapsed = ValueNotifier<Duration>(Duration.zero);

  static String? activeCallId;
  static String? peerName;

  static RTCPeerConnection? _pc;
  static MediaStream? _localStream;
  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _docSub;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _candidateSub;
  static Timer? _elapsedTimer;
  static Timer? _idleTimer;
  static DateTime? _activeSince;

  static const Map<String, dynamic> _rtcConfig = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
    ],
  };

  /// Emits the newest ringing call for [uid], or null when there is none.
  /// The emitted map carries the doc id under the 'callId' key.
  ///
  /// NOTE: Firestore needs a composite index on
  /// calls (calleeId ASC, status ASC, createdAt DESC) for this query.
  static Stream<Map<String, dynamic>?> incomingCallStream(String uid) {
    try {
      return _db
          .collection('calls')
          .where('calleeId', isEqualTo: uid)
          .where('status', isEqualTo: 'ringing')
          .orderBy('createdAt', descending: true)
          .limit(1)
          .snapshots()
          .map((snap) {
        if (snap.docs.isEmpty) return null;
        final doc = snap.docs.first;
        final data = Map<String, dynamic>.from(doc.data());
        data['callId'] = doc.id;
        return data;
      });
    } catch (e) {
      debugPrint('CallService.incomingCallStream failed: $e');
      return Stream.value(null);
    }
  }

  /// Starts an outgoing audio call. Returns an error string, or null on success.
  static Future<String?> startCall({
    required String calleeId,
    required String calleeName,
  }) async {
    try {
      final myUid = AuthService.currentUid;
      if (myUid == null) return S.notSignedIn;
      await _reset(hard: true);
      peerName = calleeName;

      final docRef = await _db.collection('calls').add({
        'callerId': myUid,
        'calleeId': calleeId,
        'callerName': AuthService.currentUser?.username ?? '',
        'status': 'ringing',
        'offer': null,
        'answer': null,
        'createdAt': FieldValue.serverTimestamp(),
      });
      final callId = docRef.id;
      activeCallId = callId;

      await _setupPeerConnection(isCaller: true, callId: callId);

      final offer = await _pc!.createOffer();
      await _pc!.setLocalDescription(offer);
      await docRef.update({
        'offer': {'sdp': offer.sdp, 'type': offer.type},
      });

      _listenForCandidates(callId: callId, collection: 'calleeCandidates');
      _watchCallDoc(callId: callId, isCaller: true);

      state.value = CallState.outgoingRinging;
      return null;
    } catch (e) {
      debugPrint('CallService.startCall failed: $e');
      await _finish();
      return S.callFailed;
    }
  }

  /// Answers a ringing call: applies the remote offer, posts our answer and
  /// flips the doc status to 'active'.
  static Future<void> acceptCall(String callId) async {
    try {
      if (AuthService.currentUid == null) return;
      final snap = await _db.collection('calls').doc(callId).get();
      final data = snap.data();
      if (data == null || data['status'] != 'ringing') return;

      await _reset(hard: true);
      activeCallId = callId;
      peerName = (data['callerName'] as String?) ?? '';

      await _setupPeerConnection(isCaller: false, callId: callId);

      final offerMap = data['offer'] as Map<String, dynamic>?;
      if (offerMap == null) {
        await _finish();
        return;
      }
      await _pc!.setRemoteDescription(
        RTCSessionDescription(
          offerMap['sdp'] as String,
          offerMap['type'] as String,
        ),
      );

      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      await _db.collection('calls').doc(callId).update({
        'answer': {'sdp': answer.sdp, 'type': answer.type},
        'status': 'active',
      });

      _listenForCandidates(callId: callId, collection: 'callerCandidates');
      _watchCallDoc(callId: callId, isCaller: false);

      state.value = CallState.active;
      _startElapsedTimer();
    } catch (e) {
      debugPrint('CallService.acceptCall failed: $e');
      await _finish();
    }
  }

  /// Rejects a ringing call.
  static Future<void> declineCall(String callId) async {
    try {
      await _db.collection('calls').doc(callId).update({'status': 'declined'});
    } catch (e) {
      debugPrint('CallService.declineCall failed: $e');
    }
    await _finish();
  }

  /// Ends the active call for both sides and tears down WebRTC.
  static Future<void> endCall() async {
    final callId = activeCallId;
    if (callId != null) {
      try {
        await _db.collection('calls').doc(callId).update({
          'status': 'ended',
          'endedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('CallService.endCall update failed: $e');
      }
    }
    await _finish();
  }

  /// Mutes/unmutes the local microphone (disables the audio track).
  static Future<void> toggleMute() async {
    try {
      muted.value = !muted.value;
      final enable = !muted.value;
      final tracks = _localStream?.getAudioTracks() ?? <MediaStreamTrack>[];
      for (final track in tracks) {
        track.enabled = enable;
      }
    } catch (e) {
      debugPrint('CallService.toggleMute failed: $e');
    }
  }

  /// Routes audio through the loudspeaker instead of the earpiece.
  static Future<void> toggleSpeaker() async {
    try {
      final next = !speakerOn.value;
      await Helper.setSpeakerphoneOn(next);
      speakerOn.value = next;
    } catch (e) {
      debugPrint('CallService.toggleSpeaker failed: $e');
    }
  }

  /// Closes the peer connection, media, subscriptions and timers.
  static Future<void> dispose() async {
    try {
      _idleTimer?.cancel();
      await _reset(hard: true);
      state.value = CallState.idle;
    } catch (e) {
      debugPrint('CallService.dispose failed: $e');
    }
  }

  // ---------------------------------------------------------------- internals

  /// Creates the peer connection, grabs the microphone and wires ICE
  /// candidates into the matching candidate subcollection.
  static Future<void> _setupPeerConnection({
    required bool isCaller,
    required String callId,
  }) async {
    _pc = await createPeerConnection(_rtcConfig);
    _localStream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': false,
    });
    final stream = _localStream!;
    for (final track in stream.getAudioTracks()) {
      await _pc!.addTrack(track, stream);
    }
    _pc!.onIceCandidate = (RTCIceCandidate candidate) {
      unawaited(_addCandidate(
        callId: callId,
        collection: isCaller ? 'callerCandidates' : 'calleeCandidates',
        candidate: candidate,
      ));
    };
  }

  static Future<void> _addCandidate({
    required String callId,
    required String collection,
    required RTCIceCandidate candidate,
  }) async {
    try {
      await _db.collection('calls').doc(callId).collection(collection).add({
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      });
    } catch (e) {
      debugPrint('CallService._addCandidate failed: $e');
    }
  }

  /// Applies remote ICE candidates as they arrive in [collection].
  static void _listenForCandidates({
    required String callId,
    required String collection,
  }) {
    try {
      unawaited(_candidateSub?.cancel());
      _candidateSub = _db
          .collection('calls')
          .doc(callId)
          .collection(collection)
          .snapshots()
          .listen((snap) {
        for (final change in snap.docChanges) {
          if (change.type != DocumentChangeType.added) continue;
          final d = change.doc.data();
          if (d == null) continue;
          if (d['candidate'] == null) continue;
          unawaited(_safeAddRemoteCandidate(
            RTCIceCandidate(
              d['candidate'] as String?,
              d['sdpMid'] as String?,
              d['sdpMLineIndex'] as int?,
            ),
          ));
        }
      });
    } catch (e) {
      debugPrint('CallService._listenForCandidates failed: $e');
    }
  }

  static Future<void> _safeAddRemoteCandidate(RTCIceCandidate c) async {
    final pc = _pc;
    if (pc == null) return;
    try {
      await pc.addCandidate(c);
    } catch (e) {
      debugPrint('CallService._safeAddRemoteCandidate failed: $e');
    }
  }

  /// Watches the call doc: caller flips to active on answer; both sides tear
  /// down on ended/declined/missed.
  static void _watchCallDoc({
    required String callId,
    required bool isCaller,
  }) {
    try {
      unawaited(_docSub?.cancel());
      _docSub = _db.collection('calls').doc(callId).snapshots().listen((snap) async {
        final data = snap.data();
        if (data == null) return;
        final status = data['status'] as String?;
        try {
          if (isCaller) {
            if (status == 'active') {
              final answerMap = data['answer'] as Map<String, dynamic>?;
              if (answerMap != null &&
                  state.value == CallState.outgoingRinging) {
                await _safeSetRemoteAnswer(answerMap);
              }
              if (state.value != CallState.active) {
                state.value = CallState.active;
                _startElapsedTimer();
              }
            } else if (status == 'declined' ||
                status == 'ended' ||
                status == 'missed') {
              await _finish();
            }
          } else {
            if (status == 'ended') await _finish();
          }
        } catch (e) {
          debugPrint('CallService._watchCallDoc handler failed: $e');
        }
      });
    } catch (e) {
      debugPrint('CallService._watchCallDoc failed: $e');
    }
  }

  static Future<void> _safeSetRemoteAnswer(Map<String, dynamic> answerMap) async {
    final pc = _pc;
    if (pc == null) return;
    try {
      await pc.setRemoteDescription(
        RTCSessionDescription(
          answerMap['sdp'] as String,
          answerMap['type'] as String,
        ),
      );
    } catch (e) {
      debugPrint('CallService._safeSetRemoteAnswer failed: $e');
    }
  }

  static void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _activeSince = DateTime.now();
    elapsed.value = Duration.zero;
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final since = _activeSince;
      if (since != null) elapsed.value = DateTime.now().difference(since);
    });
  }

  /// Tears down WebRTC + listeners, moves to ended, then back to idle shortly
  /// after so the next call can start cleanly.
  static Future<void> _finish() async {
    await _reset(hard: true);
    state.value = CallState.ended;
    _scheduleIdle();
  }

  static void _scheduleIdle() {
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(seconds: 2), () {
      if (state.value == CallState.ended) state.value = CallState.idle;
    });
  }

  static Future<void> _reset({required bool hard}) async {
    try {
      await _docSub?.cancel();
    } catch (_) {}
    try {
      await _candidateSub?.cancel();
    } catch (_) {}
    _docSub = null;
    _candidateSub = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _activeSince = null;
    if (hard) {
      try {
        await _pc?.close();
      } catch (_) {}
      try {
        await _localStream?.dispose();
      } catch (_) {}
      _pc = null;
      _localStream = null;
      activeCallId = null;
      peerName = null;
      muted.value = false;
      speakerOn.value = false;
      elapsed.value = Duration.zero;
    }
  }
}

import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';

class AudioPlayerService {
  AudioPlayerService()
      : _player = AudioPlayer(
          audioLoadConfiguration: const AudioLoadConfiguration(
            // Default Android waits 2.5s of buffer before play — feels laggy.
            androidLoadControl: AndroidLoadControl(
              minBufferDuration: Duration(seconds: 8),
              maxBufferDuration: Duration(seconds: 24),
              bufferForPlaybackDuration: Duration(milliseconds: 180),
              bufferForPlaybackAfterRebufferDuration: Duration(
                milliseconds: 600,
              ),
              prioritizeTimeOverSizeThresholds: true,
            ),
            darwinLoadControl: DarwinLoadControl(
              automaticallyWaitsToMinimizeStalling: false,
              preferredForwardBufferDuration: Duration(seconds: 4),
            ),
          ),
        );

  final AudioPlayer _player;

  AudioPlayer get player => _player;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<bool> get playingStream => _player.playingStream;

  /// Desktop / mobile file path.
  Future<Duration?> loadFile(String path) async {
    return _player.setFilePath(path);
  }

  /// Web-safe: play from in-memory bytes (blob/file picker).
  Future<Duration?> loadBytes(
    Uint8List bytes, {
    required String contentType,
  }) async {
    await _player.setAudioSource(_BytesAudioSource(bytes, contentType));
    return _player.duration;
  }

  Future<Duration?> loadUrl(String url) async {
    return _player.setUrl(url);
  }

  Future<void> play() => _player.play();
  Future<void> pause() => _player.pause();
  Future<void> stop() async {
    await _player.stop();
    await _player.seek(Duration.zero);
  }

  Future<void> setLoop(bool on) =>
      _player.setLoopMode(on ? LoopMode.one : LoopMode.off);

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.5));

  Future<void> dispose() => _player.dispose();
}

class _BytesAudioSource extends StreamAudioSource {
  _BytesAudioSource(this._bytes, this._contentType);

  final Uint8List _bytes;
  final String _contentType;

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    start ??= 0;
    end ??= _bytes.length;
    return StreamAudioResponse(
      sourceLength: _bytes.length,
      contentLength: end - start,
      offset: start,
      stream: Stream.value(_bytes.sublist(start, end)),
      contentType: _contentType,
    );
  }
}

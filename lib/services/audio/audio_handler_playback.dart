part of 'audio_handler.dart';

/// Connect, retry and state publishing of the playback pipeline.
extension _AudioHandlerPlayback on LinefmAudioHandler {
  Future<void> _connect(Station station, int gen) async {
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(connectTimeout, () {
      if (gen == _generation) _onFailure('timeout');
    });
    try {
      final url = await streamUrlResolver(station);
      if (gen != _generation) return;
      await _player.load(url);
      // A newer switch (or stop) happened while this stream was
      // loading. Starting it now would play the old station under the UI of
      // the new one.
      if (gen != _generation) return;
      // Starting playback takes the audio focus again (just_audio activates
      // the audio session on every play). Android grants it without ever
      // ending an earlier duck, so a duck from before (the alarm tone, a
      // navigation prompt) would keep the new stream at a fraction of its
      // volume for good.
      if (_ducked) {
        _ducked = false;
        await _applyVolume();
        if (gen != _generation) return;
      }
      await _player.play();
    } on Object catch (e) {
      if (gen == _generation) _onFailure('$e');
    }
  }

  void _onSignal(RadioSignal signal) {
    if (_desired == null) return;
    switch (signal) {
      case RadioSignal.playing:
        _timeoutTimer?.cancel();
        _reconnectAttempt = 0;
        _stallTimer?.cancel();
        if (_progressSeen) _armStallWatchdog();
        _markPlaying();
      case RadioSignal.buffering:
        // A short rebuffer during operation does not change the status,
        // but one that never ends is a silent drop (e.g. at a track change).
        if (_state.status == PlayerStatus.playing) _armStallWatchdog();
      case RadioSignal.ended:
      case RadioSignal.error:
        _onFailure(signal.name);
      case RadioSignal.idle:
        // The backend released the stream on its own (some backends report
        // the end of a live stream as idle instead of completed). Stops and
        // switches leave the playing status first, so this is a drop.
        if (_state.status == PlayerStatus.playing) _onFailure('idle');
    }
  }

  void _onProgress() {
    if (_desired == null) return;
    _progressSeen = true;
    if (_state.status == PlayerStatus.playing) _armStallWatchdog();
  }

  /// (Re)starts the stall watchdog for the current connection.
  void _armStallWatchdog() {
    _stallTimer?.cancel();
    // Every place that ends or replaces the connection cancels this timer
    // first, so when it fires the connection is still the current one.
    _stallTimer = Timer(stallTimeout, () {
      if (_state.status != PlayerStatus.playing) return;
      logInfo('Playback stalled for ${stallTimeout.inSeconds} s, reconnecting');
      _onFailure('stall');
    });
  }

  void _markPlaying() {
    if (_state.status == PlayerStatus.playing) return;
    final gen = _generation;
    // Set by playStation before any signal of the connection can arrive.
    final elapsed = DateTime.now().difference(_connectStartedAt!);
    final remaining = minConnectDuration - elapsed;
    if (_state.status == PlayerStatus.connecting && remaining > Duration.zero) {
      _minDurationTimer?.cancel();
      _minDurationTimer = Timer(remaining, () {
        if (gen == _generation && _desired != null) {
          _emit(_state.copyWith(status: PlayerStatus.playing));
        }
      });
      return;
    }
    _emit(_state.copyWith(status: PlayerStatus.playing));
  }

  void _onFailure(String reason) {
    // Every caller runs for the current connection, which has a station.
    final station = _desired!;
    // Repeated report of the same drop, reconnect is already scheduled.
    if (_reconnectTimer?.isActive ?? false) return;
    _errorMessage = reason;
    _timeoutTimer?.cancel();
    _minDurationTimer?.cancel();
    _stallTimer?.cancel();
    // First connect failed: error immediately (UI shows retry).
    // Drop of a running playback: reconnect automatically.
    final wasEstablished =
        _state.status == PlayerStatus.playing ||
        _state.status == PlayerStatus.reconnecting;
    final delay = wasEstablished
        ? reconnectPolicy.delayFor(_reconnectAttempt)
        : null;
    if (delay == null) {
      _generation++;
      _desired = null;
      _cancelTimers();
      _emit(_state.copyWith(status: PlayerStatus.error));
      unawaited(_player.stop().catchError((Object _) {}));
      return;
    }
    _reconnectAttempt++;
    _progressSeen = false;
    logInfo(
      'Stream dropped ($reason), reconnect $_reconnectAttempt/'
      '${reconnectPolicy.maxAttempts} in ${delay.inMilliseconds} ms',
    );
    final gen = ++_generation;
    _emit(_state.copyWith(status: PlayerStatus.reconnecting));
    unawaited(_player.stop().catchError((Object _) {}));
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () {
      if (gen == _generation && _desired == station) {
        unawaited(_connect(station, gen));
      }
    });
  }

  Future<void> _skip(int step) async {
    final current = _desired ?? _state.station ?? _recent;
    final index = current == null ? -1 : stationsCatalog.indexOf(current);
    final n = stationsCatalog.length;
    final next = stationsCatalog[((index < 0 ? 0 : index + step) % n + n) % n];
    await playStation(next);
  }

  Future<void> _applyVolume() async {
    final v = _ducked ? _state.volume * 0.3 : _state.volume;
    try {
      await _player.setVolume(v);
    } on Object catch (e) {
      _errorMessage = '$e';
    }
  }

  void _cancelTimers() {
    _reconnectTimer?.cancel();
    _timeoutTimer?.cancel();
    _minDurationTimer?.cancel();
    _stallTimer?.cancel();
  }

  void _emit(PlayerUiState s) {
    _state = s;
    if (!_controller.isClosed) _controller.add(s);
    _publishPlaybackState();
  }

  void _publishPlaybackState() {
    playbackState.add(
      LinefmAudioHandler.playbackStateFor(
        _state.status,
        errorMessage: LinefmAudioHandler.userErrorMessage(),
      ),
    );
  }
}

GestureDetector(
onHorizontalDragUpdate: (details) => _handleWaveformSeek(details.localPosition.dx),
onTapDown: (details) => _handleWaveformSeek(details.localPosition.dx),
child: WaveformDisplay(controller: _waveController),
),
import 'package:flutter/material.dart';
import 'package:audio_waveforms/audio_waveforms.dart';

class WaveformDisplay extends StatelessWidget {
  final PlayerController controller;

  const WaveformDisplay({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 200,
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(50),
        borderRadius: BorderRadius.circular(20),
      ),
      child: AudioFileWaveforms(
        size: Size(MediaQuery.of(context).size.width, 200),
        playerController: controller,
        enableSeekGesture: true,
        waveformType: WaveformType.fitWidth,
        playerWaveStyle: const PlayerWaveStyle(
          fixedWaveColor: Colors.white24,
          liveWaveColor: Colors.blueAccent,
          spacing: 6,
          waveThickness: 3,
        ),
      ),
    );
  }
}
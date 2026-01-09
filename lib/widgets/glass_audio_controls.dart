import 'package:flutter/material.dart';
import 'package:glassmorphism/glassmorphism.dart';

class GlassAudioControls extends StatefulWidget {
  final bool isPlaying;
  final VoidCallback onPlayPause;
  final Function(double) onSpeedChanged;
  final Function(double) onPitchChanged;
  // Thêm 2 hàm xử lý tua nhạc
  final VoidCallback onSeekBack;
  final VoidCallback onSeekForward;

  const GlassAudioControls({
    super.key,
    required this.isPlaying,
    required this.onPlayPause,
    required this.onSpeedChanged,
    required this.onPitchChanged,
    required this.onSeekBack,
    required this.onSeekForward,
  });

  @override
  State<GlassAudioControls> createState() => _GlassAudioControlsState();
}

class _GlassAudioControlsState extends State<GlassAudioControls> {
  double _speed = 1.0;
  double _pitch = 1.0;

  @override
  Widget build(BuildContext context) {
    return GlassmorphicContainer(
      width: MediaQuery.of(context).size.width * 0.9,
      height: 240,
      borderRadius: 20,
      blur: 20,
      alignment: Alignment.center,
      border: 2,
      linearGradient: LinearGradient(colors: [Colors.white.withAlpha(20), Colors.white.withAlpha(10)]),
      borderGradient: LinearGradient(colors: [Colors.white.withAlpha(100), Colors.cyanAccent.withAlpha(100)]),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Phần hiển thị Speed/Pitch (giữ nguyên logic cũ)
          Text("Tempo: ${_speed.toStringAsFixed(2)}x", style: const TextStyle(fontWeight: FontWeight.bold)),
          Slider(value: _speed, min: 0.5, max: 2.0, onChanged: (v) { setState(() => _speed = v); widget.onSpeedChanged(v); }),

          Text("Pitch: ${_pitch.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold)),
          Slider(value: _pitch, min: 0.5, max: 2.0, onChanged: (v) { setState(() => _pitch = v); widget.onPitchChanged(v); }, activeColor: Colors.orange),

          // PHẦN MỚI: DÃY NÚT ĐIỀU KHIỂN
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(icon: const Icon(Icons.replay_5, size: 40), onPressed: widget.onSeekBack), // Tua lùi 5s
              const SizedBox(width: 20),
              IconButton(
                icon: Icon(widget.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled, size: 65, color: Colors.cyanAccent),
                onPressed: widget.onPlayPause,
              ),
              const SizedBox(width: 20),
              IconButton(icon: const Icon(Icons.forward_5, size: 40), onPressed: widget.onSeekForward), // Tua đi 5s
            ],
          )
        ],
      ),
    );
  }
}
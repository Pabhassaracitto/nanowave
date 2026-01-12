import 'package:flutter/material.dart';
import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';

class ProWaveformView extends StatefulWidget {
  final PlayerController controller;
  final Duration position;
  final Duration totalDuration;
  final Function(double) onSeek;
  final List<dynamic> markers; // Truyền danh sách Marker để vẽ vạch cam

  const ProWaveformView({
    super.key,
    required this.controller,
    required this.position,
    required this.totalDuration,
    required this.onSeek,
    required this.markers,
  });

  @override
  State<ProWaveformView> createState() => _ProWaveformViewState();
}

class _ProWaveformViewState extends State<ProWaveformView> {
  final ScrollController _scrollController = ScrollController();
  double _waveHeight = 120.0;
  double _horizontalZoom = 1.0;

  @override
  void didUpdateWidget(ProWaveformView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Đồng bộ vị trí cuộn khi nhạc phát
    if (widget.totalDuration.inMilliseconds > 0) {
      double screenWidth = MediaQuery.of(context).size.width;
      double waveTotalWidth = screenWidth * 5 * _horizontalZoom;
      double progress = widget.position.inMilliseconds / widget.totalDuration.inMilliseconds;

      if (_scrollController.hasClients) {
        _scrollController.jumpTo(progress * waveTotalWidth);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    double waveTotalWidth = screenWidth * 5 * _horizontalZoom;

    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            // 1. Vùng sóng cuộn
            SizedBox(
              height: _waveHeight,
              child: SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: Row(
                  children: [
                    SizedBox(width: screenWidth / 2), // Padding đầu
                    GestureDetector(
                      onHorizontalDragUpdate: (d) {
                        double relX = d.localPosition.dx / waveTotalWidth;
                        widget.onSeek(relX.clamp(0.0, 1.0));
                      },
                      child: Container(
                        width: waveTotalWidth,
                        child: AudioFileWaveforms(
                          size: Size(waveTotalWidth, _waveHeight),
                          playerController: widget.controller,
                          waveformType: WaveformType.fitWidth,
                          playerWaveStyle: const PlayerWaveStyle(
                            fixedWaveColor: Colors.white24,
                            liveWaveColor: Colors.cyanAccent,
                            waveThickness: 2,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth / 2), // Padding cuối
                  ],
                ),
              ),
            ),

            // 2. Vạch Playhead tĩnh (Thiết kế Neon)
            IgnorePointer(
              child: Container(
                width: 2,
                height: _waveHeight + 10,
                decoration: BoxDecoration(
                  color: Colors.cyanAccent,
                  boxShadow: [
                    BoxShadow(color: Colors.cyanAccent.withOpacity(0.5), blurRadius: 10)
                  ],
                ),
              ),
            ),
          ],
        ),

        // 3. Thanh nắm đa năng (Kéo dọc/ngang)
        GestureDetector(
          onVerticalDragUpdate: (d) {
            setState(() => _waveHeight = (_waveHeight + d.delta.dy).clamp(80.0, 350.0));
          },
          onHorizontalDragUpdate: (d) {
            setState(() => _horizontalZoom = (_horizontalZoom + d.delta.dx / 100).clamp(0.5, 5.0));
          },
          child: _buildHandleUI(),
        ),
      ],
    );
  }

  Widget _buildHandleUI() {
    return Container(
      width: double.infinity,
      height: 30,
      color: Colors.white.withOpacity(0.05),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.unfold_more, size: 14, color: Colors.cyanAccent),
            Container(
              width: 50,
              height: 3,
              decoration: BoxDecoration(
                color: Colors.cyanAccent.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
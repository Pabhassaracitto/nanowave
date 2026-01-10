import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widgets/waveform_display.dart';
import 'widgets/glass_audio_controls.dart';
import 'widgets/loop_manager_ui.dart';
import 'widgets/recent_files_ui.dart';

class MarkerPoint {
  Duration time;
  String name;
  MarkerPoint({required this.time, required this.name});
}

class LyricLine {
  Duration time;
  String text;
  LyricLine({required this.time, required this.text});
}

void main() => runApp(const ProToneApp());

class ProToneApp extends StatelessWidget {
  const ProToneApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const MusicPlayerScreen());
}

class MusicPlayerScreen extends StatefulWidget {
  const MusicPlayerScreen({super.key});
  @override
  State<MusicPlayerScreen> createState() => _MusicPlayerScreenState();
}

class _MusicPlayerScreenState extends State<MusicPlayerScreen> {
  final AudioPlayer _player = AudioPlayer();
  final PlayerController _waveController = PlayerController();

  String fileName = "Chọn nhạc...";
  bool isPlaying = false;
  Duration? startPoint;
  Duration? endPoint;

  List<MarkerPoint> markerPoints = [];
  List<LyricLine> lyrics = [];

  int _currentTabIndex = 0;
  String _currentMode = "Loop";

  // BIẾN ĐIỀU CHỈNH SÓNG ÂM (ZOOM)
  double _waveHeight = 80.0; // Độ cao (thu to/nhỏ dọc)
  double _waveWidthScale = 1.0; // Độ dãn (thu to/nhỏ ngang)

  @override
  void initState() {
    super.initState();
    _player.positionStream.listen((pos) {
      if (_currentMode == "Loop" && startPoint != null && endPoint != null && pos >= endPoint!) {
        _player.seek(startPoint!);
      }
    });
  }

  void _handleWaveformSeek(double localX) {
    if (_player.duration == null) return;
    double screenWidth = MediaQuery.of(context).size.width;
    double waveformWidth = screenWidth * 0.8;
    double startPadding = screenWidth * 0.1;
    double relativeX = (localX - startPadding) / waveformWidth;
    relativeX = relativeX.clamp(0.0, 1.0);
    _player.seek(Duration(milliseconds: (_player.duration!.inMilliseconds * relativeX).toInt()));
  }

  // --- GIAO DIỆN CHÍNH ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Tự động đẩy giao diện lên khi bàn phím hiện
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(fileName, style: const TextStyle(fontSize: 13)),
        actions: [
          IconButton(
            icon: const Icon(Icons.grid_view_rounded, color: Colors.cyanAccent),
            onPressed: () => _showModeMenu(),
          )
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Colors.black, Colors.blueGrey], begin: Alignment.topCenter)
        ),
        child: Column(
          children: [
            if (_currentTabIndex == 0) _buildPlayerTab() else Expanded(child: _buildLibraryTab()),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTabIndex,
        onTap: (index) => setState(() => _currentTabIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.audiotrack), label: "Học tập"),
          BottomNavigationBarItem(icon: Icon(Icons.folder_shared), label: "Thư viện"),
        ],
      ),
    );
  }

  Widget _buildPlayerTab() {
    return Expanded(
      child: Column(
        children: [
          // KHU VỰC SÓNG ÂM VÀ ZOOM
          _buildWaveformSection(),

          // THANH TIẾN TRÌNH NHỎ
          _buildMiniProgressBar(),

          // KHU VỰC DANH SÁCH (MỤC LỤC/LYRICS) - Sẽ co dãn khi có bàn phím
          Expanded(child: _buildModeUI()),

          // ĐIỀU KHIỂN NHẠC (Chỉ hiện khi không gõ chữ để đỡ chật màn hình)
          if (MediaQuery.of(context).viewInsets.bottom == 0)
            GlassAudioControls(
              isPlaying: isPlaying,
              onPlayPause: () { setState(() => isPlaying = !isPlaying); isPlaying ? _player.play() : _player.pause(); },
              onSpeedChanged: (s) => _player.setSpeed(s),
              onPitchChanged: (p) => _player.setPitch(p),
              onSeekBack: () => _player.seek(_player.position - const Duration(seconds: 5)),
              onSeekForward: () => _player.seek(_player.position + const Duration(seconds: 5)),
            ),
        ],
      ),
    );
  }

  Widget _buildWaveformSection() {
    return Container(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.zoom_in, size: 16, color: Colors.white54),
              Expanded(
                child: Slider(
                  value: _waveHeight,
                  min: 40, max: 200,
                  onChanged: (v) => setState(() => _waveHeight = v),
                ),
              ),
              const Text("Độ cao sóng", style: TextStyle(fontSize: 10)),
            ],
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              GestureDetector(
                onHorizontalDragUpdate: (d) => _handleWaveformSeek(d.localPosition.dx),
                onTapDown: (d) => _handleWaveformSeek(d.localPosition.dx),
                child: SizedBox(
                  height: _waveHeight,
                  child: WaveformDisplay(controller: _waveController),
                ),
              ),
              // Vạch Marker
              if (_player.duration != null)
                ...markerPoints.map((m) {
                  double ratio = m.time.inMilliseconds / _player.duration!.inMilliseconds;
                  return Positioned(
                    left: (MediaQuery.of(context).size.width * 0.8) * ratio + (MediaQuery.of(context).size.width * 0.1),
                    child: Container(width: 2, height: _waveHeight, color: Colors.orange),
                  );
                }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniProgressBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: StreamBuilder<Duration>(
        stream: _player.positionStream,
        builder: (context, snapshot) {
          return ProgressBar(
            progress: snapshot.data ?? Duration.zero,
            total: _player.duration ?? Duration.zero,
            onSeek: (d) => _player.seek(d),
            barHeight: 3, thumbRadius: 5,
          );
        },
      ),
    );
  }

  Widget _buildModeUI() {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: _getCurrentModeWidget(),
    );
  }

  Widget _getCurrentModeWidget() {
    if (_currentMode == "Mark") return _buildMarkList();
    if (_currentMode == "Lyrics") return _buildLyricsList();
    return LoopManagerUI(
      start: startPoint, end: endPoint,
      onSetA: () => setState(() => startPoint = _player.position),
      onSetB: () => setState(() => endPoint = _player.position),
      onClear: () => setState(() { startPoint = null; endPoint = null; }),
    );
  }

  Widget _buildMarkList() {
    return Column(
      children: [
        ListTile(
          title: const Text("MỤC LỤC ÂM THANH", style: TextStyle(fontWeight: FontWeight.bold)),
          trailing: IconButton(
            icon: const Icon(Icons.add_circle, color: Colors.orange),
            onPressed: () => setState(() => markerPoints.add(MarkerPoint(time: _player.position, name: "Mốc mới"))),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: markerPoints.length,
            itemBuilder: (context, index) {
              return ListTile(
                leading: Text("${markerPoints[index].time.inMinutes}:${(markerPoints[index].time.inSeconds % 60).toString().padLeft(2, '0')}", style: const TextStyle(color: Colors.orange)),
                title: TextFormField(
                  initialValue: markerPoints[index].name,
                  onChanged: (v) => markerPoints[index].name = v,
                  style: const TextStyle(fontSize: 14),
                ),
                trailing: IconButton(icon: const Icon(Icons.delete, size: 18), onPressed: () => setState(() => markerPoints.removeAt(index))),
                onTap: () => _player.seek(markerPoints[index].time),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLyricsList() {
    return Column(
      children: [
        TextButton.icon(onPressed: _importLyrics, icon: const Icon(Icons.upload), label: const Text("Nạp Lyrics")),
        Expanded(
          child: ListView.builder(
            itemCount: lyrics.length,
            itemBuilder: (context, index) {
              return ListTile(
                dense: true,
                leading: Text("${lyrics[index].time.inMinutes}:${(lyrics[index].time.inSeconds % 60).toString().padLeft(2, '0')}", style: const TextStyle(color: Colors.cyanAccent)),
                title: TextFormField(
                  initialValue: lyrics[index].text,
                  onChanged: (v) => lyrics[index].text = v,
                ),
                trailing: IconButton(icon: const Icon(Icons.timer), onPressed: () => setState(() => lyrics[index].time = _player.position)),
                onTap: () => _player.seek(lyrics[index].time),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- CÁC HÀM PHỤ TRỢ ---
  void _showModeMenu() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.grey[900],
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(leading: const Icon(Icons.repeat), title: const Text("Vòng lặp"), onTap: () { setState(() => _currentMode = "Loop"); Navigator.pop(context); }),
          ListTile(leading: const Icon(Icons.list), title: const Text("Mục lục"), onTap: () { setState(() => _currentMode = "Mark"); Navigator.pop(context); }),
          ListTile(leading: const Icon(Icons.lyrics), title: const Text("Lời nhạc"), onTap: () { setState(() => _currentMode = "Lyrics"); Navigator.pop(context); }),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Future<void> _importLyrics() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.any);
    if (result != null && result.files.single.path != null) {
      final content = await File(result.files.single.path!).readAsString();
      List<LyricLine> temp = [];
      for (var line in content.split('\n')) {
        if (line.trim().isNotEmpty) temp.add(LyricLine(time: Duration.zero, text: line.trim()));
      }
      setState(() { lyrics = temp; _currentMode = "Lyrics"; });
    }
  }

  Widget _buildLibraryTab() {
    return Column(
      children: [
        const SizedBox(height: 20),
        ElevatedButton(onPressed: () async {
          FilePickerResult? r = await FilePicker.platform.pickFiles(type: FileType.audio);
          if (r != null) {
            setState(() { fileName = r.files.single.name; isPlaying = true; _currentTabIndex = 0; });
            await _player.setFilePath(r.files.single.path!);
            await _waveController.preparePlayer(path: r.files.single.path!, shouldExtractWaveform: true);
            _player.play();
          }
        }, child: const Text("MỞ FILE NHẠC")),
        Expanded(child: RecentFilesUI(recentFiles: const [], onFileTap: (i) {})),
      ],
    );
  }
}
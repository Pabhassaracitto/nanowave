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

// 1. Lớp lưu trữ mốc đánh dấu (Mục lục)
class MarkerPoint {
  Duration time;
  String name;
  MarkerPoint({required this.time, required this.name});
}

// 2. Lớp lưu trữ lời nhạc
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

  String fileName = "Chọn nhạc để bắt đầu";
  bool isPlaying = false;
  Duration? startPoint;
  Duration? endPoint;

  List<String> recentFileNames = [];
  List<String> recentFilePaths = [];

  // Dữ liệu chính
  List<MarkerPoint> markerPoints = []; // Danh sách Mark (Mục lục)
  List<LyricLine> lyrics = [];         // Danh sách Lời nhạc

  int _currentTabIndex = 0;
  String _currentMode = "Loop";

  @override
  void initState() {
    super.initState();
    _loadRecentFiles();
    _player.positionStream.listen((pos) {
      if (_currentMode == "Loop" && startPoint != null && endPoint != null && pos >= endPoint!) {
        _player.seek(startPoint!);
      }
    });
  }

  // --- XỬ LÝ SÓNG ÂM ---
  void _handleWaveformSeek(double localX) {
    if (_player.duration == null) return;
    double screenWidth = MediaQuery.of(context).size.width;
    double waveformWidth = screenWidth * 0.8;
    double startPadding = screenWidth * 0.1;
    double relativeX = (localX - startPadding) / waveformWidth;
    relativeX = relativeX.clamp(0.0, 1.0);
    _player.seek(Duration(milliseconds: (_player.duration!.inMilliseconds * relativeX).toInt()));
  }

  // --- XỬ LÝ LYRICS (Sửa lỗi không hiện file txt) ---
  Future<void> _importLyrics() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.any);
    if (result != null && result.files.single.path != null) {
      final file = File(result.files.single.path!);
      final content = await file.readAsString();
      List<LyricLine> temp = [];
      final regExp = RegExp(r"\[(\d+):(\d+\.?\d*)\](.*)");

      for (var line in content.split('\n')) {
        if (line.trim().isEmpty) continue;
        final match = regExp.firstMatch(line);
        if (match != null) {
          final m = int.parse(match.group(1)!);
          final s = double.parse(match.group(2)!);
          temp.add(LyricLine(time: Duration(milliseconds: (m * 60000 + s * 1000).toInt()), text: match.group(3)!.trim()));
        } else {
          // Nếu là file txt thường, gán thời gian là 0 để hiện ra màn hình
          temp.add(LyricLine(time: Duration.zero, text: line.trim()));
        }
      }
      setState(() { lyrics = temp; _currentMode = "Lyrics"; });
    }
  }

  // --- CÁC HÀM TIỆN ÍCH ---
  String _formatDuration(Duration d) {
    return "${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}";
  }

  Future<void> _loadRecentFiles() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      recentFileNames = prefs.getStringList('recentNames') ?? [];
      recentFilePaths = prefs.getStringList('recentPaths') ?? [];
    });
  }

  Future<void> _playFile(String name, String path) async {
    try {
      setState(() { fileName = name; isPlaying = true; _currentTabIndex = 0; markerPoints.clear(); lyrics.clear(); });
      await _player.setFilePath(path);
      await _waveController.preparePlayer(path: path, shouldExtractWaveform: true);
      _player.play();
    } catch (e) { debugPrint("Lỗi: $e"); }
  }

  // --- GIAO DIỆN CHÍNH ---
  Widget _buildPlayerTab() {
    return Column(
      children: [
        const SizedBox(height: 10),
        Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onHorizontalDragUpdate: (d) => _handleWaveformSeek(d.localPosition.dx),
              onTapDown: (d) => _handleWaveformSeek(d.localPosition.dx),
              child: WaveformDisplay(controller: _waveController),
            ),
            // Vẽ các vạch Mark màu cam trên sóng
            if (_player.duration != null)
              ...markerPoints.map((m) {
                double ratio = m.time.inMilliseconds / _player.duration!.inMilliseconds;
                return Positioned(
                  left: (MediaQuery.of(context).size.width * 0.8) * ratio + (MediaQuery.of(context).size.width * 0.1),
                  child: Container(width: 2, height: 60, color: Colors.orange),
                );
              }),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: StreamBuilder<Duration>(
            stream: _player.positionStream,
            builder: (context, snapshot) {
              return ProgressBar(
                progress: snapshot.data ?? Duration.zero,
                total: _player.duration ?? Duration.zero,
                onSeek: (d) => _player.seek(d),
                progressBarColor: Colors.cyanAccent,
                thumbColor: Colors.cyanAccent,
              );
            },
          ),
        ),
        Expanded(child: _buildModeUI()),
        GlassAudioControls(
          isPlaying: isPlaying,
          onPlayPause: () { setState(() => isPlaying = !isPlaying); isPlaying ? _player.play() : _player.pause(); },
          onSpeedChanged: (s) => _player.setSpeed(s),
          onPitchChanged: (p) => _player.setPitch(p),
          onSeekBack: () => _player.seek(_player.position - const Duration(seconds: 5)),
          onSeekForward: () => _player.seek(_player.position + const Duration(seconds: 5)),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildModeUI() {
    switch (_currentMode) {
      case "Mark":
        return _buildMarkMode();
      case "Lyrics":
        return _buildLyricsMode();
      default:
        return LoopManagerUI(
          start: startPoint, end: endPoint,
          onSetA: () => setState(() => startPoint = _player.position),
          onSetB: () => setState(() => endPoint = _player.position),
          onClear: () => setState(() { startPoint = null; endPoint = null; }),
        );
    }
  }

  // GIAO DIỆN MARK (MỤC LỤC)
  Widget _buildMarkMode() {
    return Column(
      children: [
        ElevatedButton.icon(
          onPressed: () => setState(() => markerPoints.add(MarkerPoint(time: _player.position, name: "Điểm mới"))),
          icon: const Icon(Icons.add_location),
          label: const Text("THÊM MỐC MỤC LỤC"),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: markerPoints.length,
            itemBuilder: (context, index) {
              return ListTile(
                leading: Text(_formatDuration(markerPoints[index].time), style: const TextStyle(color: Colors.orange)),
                title: TextFormField(
                  initialValue: markerPoints[index].name,
                  onChanged: (v) => markerPoints[index].name = v,
                  decoration: const InputDecoration(hintText: "Tên mốc...", border: InputBorder.none),
                ),
                onTap: () => _player.seek(markerPoints[index].time),
                trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => markerPoints.removeAt(index))),
              );
            },
          ),
        )
      ],
    );
  }

  // GIAO DIỆN LYRICS
  Widget _buildLyricsMode() {
    return Column(
      children: [
        ElevatedButton.icon(onPressed: _importLyrics, icon: const Icon(Icons.upload_file), label: const Text("NẠP FILE LỜI (.txt)")),
        Expanded(
          child: ListView.builder(
            itemCount: lyrics.length,
            itemBuilder: (context, index) {
              return ListTile(
                dense: true,
                leading: Text(_formatDuration(lyrics[index].time), style: const TextStyle(color: Colors.cyanAccent)),
                title: TextFormField(
                  initialValue: lyrics[index].text,
                  onChanged: (v) => lyrics[index].text = v,
                  decoration: const InputDecoration(border: InputBorder.none),
                ),
                onTap: () => _player.seek(lyrics[index].time),
                trailing: IconButton(
                  icon: const Icon(Icons.access_time, size: 20),
                  onPressed: () => setState(() => lyrics[index].time = _player.position),
                ),
              );
            },
          ),
        )
      ],
    );
  }

  Widget _buildLibraryTab() {
    return Column(
      children: [
        const SizedBox(height: 40),
        ElevatedButton.icon(onPressed: () async {
          FilePickerResult? r = await FilePicker.platform.pickFiles(type: FileType.audio);
          if (r != null) _playFile(r.files.single.name, r.files.single.path!);
        }, icon: const Icon(Icons.add), label: const Text("MỞ FILE NHẠC")),
        Expanded(child: RecentFilesUI(recentFiles: recentFileNames, onFileTap: (index) async {
          final prefs = await SharedPreferences.getInstance();
          final paths = prefs.getStringList('recentPaths') ?? [];
          _playFile(recentFileNames[index], paths[index]);
        })),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(fileName, style: const TextStyle(fontSize: 14)),
        backgroundColor: Colors.black,
        actions: [IconButton(icon: const Icon(Icons.grid_view_rounded, color: Colors.cyanAccent), onPressed: () {
          showModalBottomSheet(context: context, backgroundColor: Colors.grey[900], builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(leading: const Icon(Icons.repeat), title: const Text("Chế độ Lặp (Loop)"), onTap: () { setState(() => _currentMode = "Loop"); Navigator.pop(context); }),
              ListTile(leading: const Icon(Icons.location_on), title: const Text("Chế độ Mục lục (Mark)"), onTap: () { setState(() => _currentMode = "Mark"); Navigator.pop(context); }),
              ListTile(leading: const Icon(Icons.lyrics), title: const Text("Chế độ Lời nhạc (Lyrics)"), onTap: () { setState(() => _currentMode = "Lyrics"); Navigator.pop(context); }),
            ],
          ));
        })],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Colors.black, Colors.blueGrey], begin: Alignment.bottomCenter)),
        child: _currentTabIndex == 0 ? _buildPlayerTab() : _buildLibraryTab(),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTabIndex,
        onTap: (index) => setState(() => _currentTabIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.play_circle), label: "Phát nhạc"),
          BottomNavigationBarItem(icon: Icon(Icons.folder), label: "Thư viện"),
        ],
      ),
    );
  }
}
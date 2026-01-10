import 'dart:io'; // Quan trọng để đọc file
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

// 1. Lớp lưu trữ cấu trúc lời nhạc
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
      home: const MusicPlayerScreen()
  );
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
  List<Duration> markers = [];
  List<LyricLine> lyrics = []; // Danh sách lời nhạc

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

  // --- HÀM TƯƠNG TÁC SÓNG ÂM ---
  void _handleWaveformSeek(double localX) {
    if (_player.duration == null) return;
    double screenWidth = MediaQuery.of(context).size.width;
    double waveformWidth = screenWidth * 0.8;
    double startPadding = screenWidth * 0.1;

    double relativeX = (localX - startPadding) / waveformWidth;
    relativeX = relativeX.clamp(0.0, 1.0);

    final seekPos = Duration(milliseconds: (_player.duration!.inMilliseconds * relativeX).toInt());
    _player.seek(seekPos);
  }

  // --- HÀM NẠP LỜI NHẠC ---
  Future<void> _importLyrics() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'lrc'],
    );
    if (result != null && result.files.single.path != null) {
      final file = File(result.files.single.path!);
      final content = await file.readAsString();

      List<LyricLine> tempLyrics = [];
      // Regex để đọc định dạng [phút:giây] lời bài hát
      final regExp = RegExp(r"\[(\d+):(\d+\.?\d*)\](.*)");

      for (var line in content.split('\n')) {
        final match = regExp.firstMatch(line);
        if (match != null) {
          final minutes = int.parse(match.group(1)!);
          final seconds = double.parse(match.group(2)!);
          final text = match.group(3)!.trim();
          final duration = Duration(milliseconds: (minutes * 60000 + seconds * 1000).toInt());
          tempLyrics.add(LyricLine(time: duration, text: text));
        }
      }

      setState(() {
        lyrics = tempLyrics;
        _currentMode = "Lyrics";
      });
    }
  }

  // --- LOGIC HỆ THỐNG ---
  Future<void> _loadRecentFiles() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      recentFileNames = prefs.getStringList('recentNames') ?? [];
      recentFilePaths = prefs.getStringList('recentPaths') ?? [];
    });
  }

  Future<void> _saveRecentFile(String name, String path) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> cNames = List.from(recentFileNames);
    List<String> cPaths = List.from(recentFilePaths);
    int idx = cPaths.indexOf(path);
    if (idx != -1) { cNames.removeAt(idx); cPaths.removeAt(idx); }
    cNames.insert(0, name); cPaths.insert(0, path);
    if (cNames.length > 8) { cNames.removeLast(); cPaths.removeLast(); }
    await prefs.setStringList('recentNames', cNames);
    await prefs.setStringList('recentPaths', cPaths);
    setState(() { recentFileNames = cNames; recentFilePaths = cPaths; });
  }

  Future<void> _playFile(String name, String path) async {
    try {
      setState(() { fileName = name; isPlaying = true; _currentTabIndex = 0; markers.clear(); });
      await _player.setFilePath(path);
      await _waveController.preparePlayer(path: path, shouldExtractWaveform: true);
      await _saveRecentFile(name, path);
      _player.play();
    } catch (e) { debugPrint("Lỗi: $e"); }
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result != null && result.files.single.path != null) {
      _playFile(result.files.single.name, result.files.single.path!);
    }
  }

  // --- GIAO DIỆN ---
  Widget _buildPlayerTab() {
    return Column(
      children: [
        const SizedBox(height: 10),
        // SÓNG ÂM CÓ THỂ CHẠM/KÉO
        Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onHorizontalDragUpdate: (d) => _handleWaveformSeek(d.localPosition.dx),
              onTapDown: (d) => _handleWaveformSeek(d.localPosition.dx),
              child: WaveformDisplay(controller: _waveController),
            ),
            if (_player.duration != null)
              ...markers.map((mark) {
                double ratio = mark.inMilliseconds / _player.duration!.inMilliseconds;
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

        // PHẦN HIỂN THỊ CHẾ ĐỘ (LOOP / MARK / LYRICS)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: _buildModeUI(),
          ),
        ),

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
    if (_currentMode == "Loop") {
      return LoopManagerUI(
        start: startPoint, end: endPoint,
        onSetA: () => setState(() => startPoint = _player.position),
        onSetB: () => setState(() => endPoint = _player.position),
        onClear: () => setState(() { startPoint = null; endPoint = null; }),
      );
    } else if (_currentMode == "Mark") {
      return Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(onPressed: () => setState(() => markers.add(_player.position)), icon: const Icon(Icons.location_on), label: const Text("ĐÁNH DẤU")),
              const SizedBox(width: 10),
              TextButton(onPressed: () => setState(() => markers.clear()), child: const Text("XÓA HẾT")),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                children: markers.map((m) => Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: InputChip(
                    label: Text("${m.inMinutes}:${(m.inSeconds % 60).toString().padLeft(2, '0')}"),
                    onPressed: () => _player.seek(m),
                    onDeleted: () => setState(() => markers.remove(m)),
                  ),
                )).toList(),
              ),
            ),
          )
        ],
      );
    } else {
      // MODE LYRICS
      return Column(
        children: [
          ElevatedButton.icon(onPressed: _importLyrics, icon: const Icon(Icons.upload_file), label: const Text("NẠP FILE LYRICS")),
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
  }

  Widget _buildLibraryTab() {
    return Column(
      children: [
        const SizedBox(height: 40),
        ElevatedButton.icon(onPressed: _pickFile, icon: const Icon(Icons.add), label: const Text("MỞ FILE NHẠC"), style: ElevatedButton.styleFrom(minimumSize: const Size(200, 50))),
        const SizedBox(height: 30),
        Expanded(child: RecentFilesUI(recentFiles: recentFileNames, onFileTap: (index) => _playFile(recentFileNames[index], recentFilePaths[index]))),
      ],
    );
  }

  void _showModeMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(leading: const Icon(Icons.repeat), title: const Text("Chế độ Lặp đoạn (Loop)"), onTap: () { setState(() => _currentMode = "Loop"); Navigator.pop(context); }),
          ListTile(leading: const Icon(Icons.location_on), title: const Text("Chế độ Đánh dấu (Mark)"), onTap: () { setState(() => _currentMode = "Mark"); Navigator.pop(context); }),
          ListTile(leading: const Icon(Icons.lyrics), title: const Text("Chế độ Lời nhạc (Lyrics)"), onTap: () { setState(() => _currentMode = "Lyrics"); Navigator.pop(context); }),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(fileName, style: const TextStyle(fontSize: 14)),
        backgroundColor: Colors.black,
        actions: [IconButton(icon: const Icon(Icons.grid_view_rounded, color: Colors.cyanAccent), onPressed: _showModeMenu)],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Colors.black, Colors.blueGrey], begin: Alignment.bottomCenter)),
        child: _currentTabIndex == 0 ? _buildPlayerTab() : _buildLibraryTab(),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTabIndex,
        selectedItemColor: Colors.cyanAccent,
        onTap: (index) => setState(() => _currentTabIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.music_note), label: "Trình phát"),
          BottomNavigationBarItem(icon: Icon(Icons.library_music), label: "Thư viện"),
        ],
      ),
    );
  }

  @override
  void dispose() { _player.dispose(); _waveController.dispose(); super.dispose(); }
}
import 'dart:io';
import 'dart:convert';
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

// --- Cấu trúc dữ liệu ---
class MarkerPoint {
  Duration time;
  String name;
  MarkerPoint({required this.time, required this.name});
  Map toJson() => {'time': time.inMilliseconds, 'name': name};
}

class LyricLine {
  Duration time;
  String text;
  LyricLine({required this.time, required this.text});
  Map toJson() => {'time': time.inMilliseconds, 'text': text};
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
  // 1. Khai báo các Controller
  final AudioPlayer _player = AudioPlayer();
  final PlayerController _waveController = PlayerController();

  // 2. Các biến trạng thái và Dữ liệu (Sửa lỗi Undefined)
  String fileName = "Chọn nhạc để bắt đầu...";
  String? currentFilePath;
  bool isPlaying = false;
  Duration? startPoint;
  Duration? endPoint;

  List<MarkerPoint> markerPoints = [];
  List<LyricLine> lyrics = [];
  List<String> recentFileNames = [];
  List<String> recentFilePaths = [];

  int _currentTabIndex = 0;
  String _currentMode = "Loop";
  double _waveHeight = 100.0;

  @override
  void initState() {
    super.initState();
    _loadAppState(); // Tải danh sách file gần đây khi mở app
    _player.positionStream.listen((pos) {
      if (_currentMode == "Loop" && startPoint != null && endPoint != null && pos >= endPoint!) {
        _player.seek(startPoint!);
      }
    });
  }

  // --- HÀM LOGIC CHÍNH (Sửa lỗi _playFile undefined) ---

  // Tải danh sách file đã mở từ bộ nhớ máy
  Future<void> _loadAppState() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      recentFileNames = prefs.getStringList('recentNames') ?? [];
      recentFilePaths = prefs.getStringList('recentPaths') ?? [];
    });
  }

  // Tải Marker và Lyrics riêng của từng file nhạc
  Future<void> _loadFileData(String path) async {
    final prefs = await SharedPreferences.getInstance();
    String? mJson = prefs.getString('${path}_markers');
    if (mJson != null) {
      Iterable l = jsonDecode(mJson);
      markerPoints = l.map((e) => MarkerPoint(time: Duration(milliseconds: e['time']), name: e['name'])).toList();
    } else { markerPoints = []; }

    String? lyJson = prefs.getString('${path}_lyrics');
    if (lyJson != null) {
      Iterable l = jsonDecode(lyJson);
      lyrics = l.map((e) => LyricLine(time: Duration(milliseconds: e['time']), text: e['text'])).toList();
    } else { lyrics = []; }
    setState(() {});
  }

  // Lưu Marker và Lyrics vào bộ nhớ
  Future<void> _saveCurrentFileData() async {
    if (currentFilePath == null) return;
    final prefs = await SharedPreferences.getInstance();
    String markersJson = jsonEncode(markerPoints.map((e) => e.toJson()).toList());
    await prefs.setString('${currentFilePath}_markers', markersJson);
    String lyricsJson = jsonEncode(lyrics.map((e) => e.toJson()).toList());
    await prefs.setString('${currentFilePath}_lyrics', lyricsJson);
  }

  // Hàm phát file nhạc (Quan trọng nhất)
  Future<void> _playFile(String name, String path) async {
    try {
      await _saveCurrentFileData(); // Lưu bài trước đó
      setState(() {
        fileName = name;
        currentFilePath = path;
        isPlaying = true;
        _currentTabIndex = 0;
        startPoint = null;
        endPoint = null;
      });

      await _player.setFilePath(path);
      await _waveController.preparePlayer(path: path, shouldExtractWaveform: true);
      await _loadFileData(path); // Tải dữ liệu của bài mới

      // Cập nhật danh sách file gần đây
      final prefs = await SharedPreferences.getInstance();
      List<String> n = List.from(recentFileNames);
      List<String> p = List.from(recentFilePaths);
      if (p.contains(path)) {
        int i = p.indexOf(path); n.removeAt(i); p.removeAt(i);
      }
      n.insert(0, name); p.insert(0, path);
      if (n.length > 10) { n.removeLast(); p.removeLast(); }
      await prefs.setStringList('recentNames', n);
      await prefs.setStringList('recentPaths', p);
      setState(() { recentFileNames = n; recentFilePaths = p; });

      _player.play();
    } catch (e) {
      debugPrint("Lỗi phát file: $e");
    }
  }

  // Hàm tua nhạc khi chạm vào sóng âm
  void _handleWaveformSeek(double localX) {
    if (_player.duration == null) return;
    double screenWidth = MediaQuery.of(context).size.width;
    double waveformWidth = screenWidth * 0.8;
    double startPadding = screenWidth * 0.1;
    double relativeX = (localX - startPadding) / waveformWidth;
    _player.seek(Duration(milliseconds: (_player.duration!.inMilliseconds * relativeX.clamp(0.0, 1.0)).toInt()));
  }

  // --- GIAO DIỆN (UI) ---

  @override
  Widget build(BuildContext context) {
    bool isKeyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(fileName, style: const TextStyle(fontSize: 13)),
        actions: [IconButton(icon: const Icon(Icons.grid_view_rounded, color: Colors.cyanAccent), onPressed: _showModeMenu)],
      ),
      body: Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Colors.black, Colors.blueGrey], begin: Alignment.topCenter)
        ),
        child: Column(
          children: [
            if (_currentTabIndex == 0) _buildPlayerTab(isKeyboardVisible)
            else Expanded(child: _buildLibraryTab()),
          ],
        ),
      ),
      bottomNavigationBar: isKeyboardVisible ? null : BottomNavigationBar(
        currentIndex: _currentTabIndex,
        onTap: (index) => setState(() => _currentTabIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.audiotrack), label: "Học tập"),
          BottomNavigationBarItem(icon: Icon(Icons.folder), label: "Thư viện"),
        ],
      ),
    );
  }

  Widget _buildPlayerTab(bool isKeyboardVisible) {
    return Expanded(
      child: Column(
        children: [
          _buildWaveZoomSlider(),
          _buildWaveformDisplay(),
          _buildMiniProgressBar(),
          Expanded(child: _buildModeUI()),
          if (!isKeyboardVisible) _buildAudioControls(),
        ],
      ),
    );
  }

  Widget _buildWaveZoomSlider() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(children: [
        const Icon(Icons.height, size: 16, color: Colors.white54),
        Expanded(child: Slider(value: _waveHeight, min: 60, max: 250, onChanged: (v) => setState(() => _waveHeight = v))),
        const Text("Độ cao sóng", style: TextStyle(fontSize: 10)),
      ]),
    );
  }

  Widget _buildWaveformDisplay() {
    double screenWidth = MediaQuery.of(context).size.width;
    double wWidth = screenWidth * 0.8;
    double startPad = screenWidth * 0.1;

    return Stack(
      alignment: Alignment.center,
      children: [
        GestureDetector(
          onHorizontalDragUpdate: (d) => _handleWaveformSeek(d.localPosition.dx),
          onTapDown: (d) => _handleWaveformSeek(d.localPosition.dx),
          child: SizedBox(height: _waveHeight, child: WaveformDisplay(controller: _waveController)),
        ),
        // Vùng hiển thị Loop A-B
        if (_player.duration != null && startPoint != null && endPoint != null)
          Positioned(
            left: startPad + (startPoint!.inMilliseconds / _player.duration!.inMilliseconds) * wWidth,
            width: ((endPoint!.inMilliseconds - startPoint!.inMilliseconds) / _player.duration!.inMilliseconds) * wWidth,
            child: Container(height: _waveHeight, color: Colors.blue.withOpacity(0.3)),
          ),
        // Các vạch Marker màu cam
        if (_player.duration != null)
          ...markerPoints.map((m) => Positioned(
            left: startPad + (m.time.inMilliseconds / _player.duration!.inMilliseconds) * wWidth,
            child: Container(width: 2, height: _waveHeight, color: Colors.orange),
          )),
      ],
    );
  }

  Widget _buildMiniProgressBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 5),
      child: StreamBuilder<Duration>(
        stream: _player.positionStream,
        builder: (context, snapshot) => ProgressBar(
          progress: snapshot.data ?? Duration.zero,
          total: _player.duration ?? Duration.zero,
          onSeek: (d) => _player.seek(d),
          barHeight: 4, thumbRadius: 6,
        ),
      ),
    );
  }

  Widget _buildAudioControls() {
    return Column(children: [
      GlassAudioControls(
        isPlaying: isPlaying,
        onPlayPause: () { setState(() => isPlaying = !isPlaying); isPlaying ? _player.play() : _player.pause(); },
        onSpeedChanged: (s) => _player.setSpeed(s),
        onPitchChanged: (p) => _player.setPitch(p),
        onSeekBack: () => _player.seek(_player.position - const Duration(seconds: 5)),
        onSeekForward: () => _player.seek(_player.position + const Duration(seconds: 5)),
      ),
      const SizedBox(height: 10),
    ]);
  }

  Widget _buildModeUI() {
    return Container(
      decoration: const BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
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
    return Column(children: [
      ListTile(
        title: const Text("MỤC LỤC BÀI HỌC", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orange)),
        trailing: IconButton(icon: const Icon(Icons.add_location_alt, color: Colors.orange), onPressed: () {
          setState(() => markerPoints.add(MarkerPoint(time: _player.position, name: "Mốc mới")));
          _saveCurrentFileData();
        }),
      ),
      Expanded(child: ListView.builder(
        itemCount: markerPoints.length,
        itemBuilder: (context, index) => ListTile(
          leading: Text("${markerPoints[index].time.inMinutes}:${(markerPoints[index].time.inSeconds % 60).toString().padLeft(2, '0')}", style: const TextStyle(color: Colors.orange, fontSize: 12)),
          title: TextFormField(
            initialValue: markerPoints[index].name,
            onChanged: (v) { markerPoints[index].name = v; _saveCurrentFileData(); },
            style: const TextStyle(fontSize: 14),
            decoration: const InputDecoration(isDense: true, border: InputBorder.none),
          ),
          trailing: IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: () {
            setState(() => markerPoints.removeAt(index)); _saveCurrentFileData();
          }),
          onTap: () => _player.seek(markerPoints[index].time),
        ),
      )),
    ]);
  }

  Widget _buildLyricsList() {
    return Column(children: [
      TextButton.icon(onPressed: _importLyrics, icon: const Icon(Icons.file_open), label: const Text("Nạp file .txt")),
      Expanded(child: ListView.builder(
        itemCount: lyrics.length,
        itemBuilder: (context, index) => ListTile(
          dense: true,
          leading: Text("${lyrics[index].time.inMinutes}:${(lyrics[index].time.inSeconds % 60).toString().padLeft(2, '0')}", style: const TextStyle(color: Colors.cyanAccent)),
          title: TextFormField(
            initialValue: lyrics[index].text,
            onChanged: (v) { lyrics[index].text = v; _saveCurrentFileData(); },
            style: const TextStyle(fontSize: 14),
            decoration: const InputDecoration(isDense: true, border: InputBorder.none),
          ),
          trailing: IconButton(icon: const Icon(Icons.more_time), onPressed: () {
            setState(() => lyrics[index].time = _player.position);
            _saveCurrentFileData();
          }),
          onTap: () => _player.seek(lyrics[index].time),
        ),
      )),
    ]);
  }

  void _showModeMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.repeat), title: const Text("Vòng lặp (Loop)"), onTap: () { setState(() => _currentMode = "Loop"); Navigator.pop(context); }),
        ListTile(leading: const Icon(Icons.format_list_bulleted), title: const Text("Mục lục (Mark)"), onTap: () { setState(() => _currentMode = "Mark"); Navigator.pop(context); }),
        ListTile(leading: const Icon(Icons.subtitles), title: const Text("Lời nhạc (Lyrics)"), onTap: () { setState(() => _currentMode = "Lyrics"); Navigator.pop(context); }),
        const SizedBox(height: 20),
      ]),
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
      _saveCurrentFileData();
    }
  }

  Widget _buildLibraryTab() {
    return Column(children: [
      const SizedBox(height: 40),
      ElevatedButton.icon(
          onPressed: () async {
            FilePickerResult? r = await FilePicker.platform.pickFiles(type: FileType.audio);
            if (r != null) _playFile(r.files.single.name, r.files.single.path!);
          },
          icon: const Icon(Icons.add),
          label: const Text("MỞ FILE NHẠC MỚI")
      ),
      const SizedBox(height: 20),
      Expanded(
          child: RecentFilesUI(
              recentFiles: recentFileNames,
              onFileTap: (index) => _playFile(recentFileNames[index], recentFilePaths[index])
          )
      ),
    ]);
  }

  @override
  void dispose() {
    _saveCurrentFileData();
    _player.dispose();
    _waveController.dispose();
    super.dispose();
  }
}
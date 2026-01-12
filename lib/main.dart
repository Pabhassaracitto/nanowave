import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- ĐƯỜNG DẪN MỚI SAU KHI PHÂN TÁCH ---
import 'models/app_models.dart';
import 'widgets/chat/ai_chat_sheet.dart';
import 'widgets/waveform/pro_waveform_view.dart';
import 'widgets/waveform/glass_audio_controls.dart';
import 'widgets/controls/loop_manager_ui.dart';
import 'widgets/lists/recent_files_ui.dart';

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
  // --- QUẢN LÝ PLAYER ---
  final AudioPlayer _player = AudioPlayer();
  final PlayerController _waveController = PlayerController();

  // --- TRẠNG THÁI NHẠC ---
  String fileName = "Chọn nhạc...";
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
  String selectedModel = "Gemini";

  @override
  void initState() {
    super.initState();
    _loadAppState();
    _player.positionStream.listen((pos) {
      if (_currentMode == "Loop" && startPoint != null && endPoint != null && pos >= endPoint!) {
        _player.seek(startPoint!);
      }
    });
  }

  // --- HÀM MỞ CỬA SỔ CHAT AI ---
  void _openAIChat() {
    // Gom tất cả lời nhạc lại thành 1 đoạn văn bản để AI hiểu ngữ cảnh
    String fullLyricsContext = lyrics.map((l) => l.text).join("\n");
    if (fullLyricsContext.isEmpty) fullLyricsContext = "Không có lời bài hát.";

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AIChatSheet(
        selectedModel: selectedModel,
        lyricsContext: fullLyricsContext,
      ),
    );
  }

  // --- LOGIC NHẠC & LƯU TRỮ (Giữ nguyên của bạn) ---
  Future<void> _loadAppState() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      recentFileNames = prefs.getStringList('recentNames') ?? [];
      recentFilePaths = prefs.getStringList('recentPaths') ?? [];
    });
  }

  Future<void> _saveCurrentFileData() async {
    if (currentFilePath == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${currentFilePath}_markers', jsonEncode(markerPoints.map((e) => e.toJson()).toList()));
    await prefs.setString('${currentFilePath}_lyrics', jsonEncode(lyrics.map((e) => e.toJson()).toList()));
  }

  Future<void> _loadFileData(String path) async {
    final prefs = await SharedPreferences.getInstance();
    String? mJson = prefs.getString('${path}_markers');
    markerPoints = mJson != null ? (jsonDecode(mJson) as List).map((e) => MarkerPoint(time: Duration(milliseconds: e['time']), name: e['name'])).toList() : [];
    String? lyJson = prefs.getString('${path}_lyrics');
    lyrics = lyJson != null ? (jsonDecode(lyJson) as List).map((e) => LyricLine(time: Duration(milliseconds: e['time']), text: e['text'])).toList() : [];
    setState(() {});
  }

  Future<void> _playFile(String name, String path) async {
    try {
      await _saveCurrentFileData();
      setState(() { fileName = name; currentFilePath = path; isPlaying = true; _currentTabIndex = 0; startPoint = null; endPoint = null; });
      await _player.setFilePath(path);
      await _waveController.preparePlayer(path: path, shouldExtractWaveform: true);
      await _loadFileData(path);
      _player.play();
    } catch (e) { debugPrint("Lỗi: $e"); }
  }

  @override
  Widget build(BuildContext context) {
    bool isKeyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(fileName, style: const TextStyle(fontSize: 13)),
        actions: [
          // 1. Chọn Model AI
          DropdownButton<String>(
            value: selectedModel,
            underline: const SizedBox(),
            icon: const Icon(Icons.auto_awesome, color: Colors.cyanAccent, size: 18),
            items: ["Gemini", "DeepSeek", "ChatGPT"].map((String v) => DropdownMenuItem(value: v, child: Text(v, style: const TextStyle(fontSize: 12)))).toList(),
            onChanged: (val) => setState(() => selectedModel = val!),
          ),
          // 2. Nút bấm mở Chat (Đã sửa lỗi sạch sẽ)
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: _openAIChat,
          ),
          // 3. Nút chọn chế độ
          IconButton(icon: const Icon(Icons.grid_view_rounded), onPressed: _showModeMenu),
        ],
      ),
      body: Column(
        children: [
          if (_currentTabIndex == 0) _buildPlayerTab(isKeyboardVisible)
          else Expanded(child: _buildLibraryTab()),
        ],
      ),
      bottomNavigationBar: isKeyboardVisible ? null : BottomNavigationBar(
        currentIndex: _currentTabIndex,
        onTap: (index) => setState(() => _currentTabIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.audiotrack), label: "Học tập"),
          BottomNavigationBarItem(icon: Icon(Icons.folder), label: "Thư viện")
        ],
      ),
    );
  }

  // --- CÁC TAB GIAO DIỆN (Giữ nguyên logic của bạn) ---
  Widget _buildPlayerTab(bool isKeyboardVisible) {
    return Expanded(
      child: StreamBuilder<Duration>(
        stream: _player.positionStream,
        builder: (context, snapshot) {
          final currentPos = snapshot.data ?? Duration.zero;
          return Column(
            children: [
              ProWaveformView(
                controller: _waveController,
                position: currentPos,
                totalDuration: _player.duration ?? Duration.zero,
                markers: markerPoints,
                onSeek: (percent) {
                  if (_player.duration != null) {
                    _player.seek(Duration(milliseconds: (_player.duration!.inMilliseconds * percent).toInt()));
                  }
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: ProgressBar(
                  progress: currentPos,
                  total: _player.duration ?? Duration.zero,
                  onSeek: (d) => _player.seek(d),
                  barHeight: 2,
                  thumbRadius: 4,
                ),
              ),
              Expanded(child: _buildModeUI()),
              if (!isKeyboardVisible) _buildAudioControls(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildModeUI() {
    return Container(
      margin: const EdgeInsets.only(top: 5),
      decoration: const BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      child: _currentMode == "Mark" ? _buildMarkList() : (_currentMode == "Lyrics" ? _buildLyricsList() : _buildLoopUI()),
    );
  }

  Widget _buildMarkList() {
    return Column(children: [
      ListTile(
          title: const Text("MỤC LỤC", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange)),
          trailing: IconButton(icon: const Icon(Icons.add_location), onPressed: () {
            setState(() => markerPoints.add(MarkerPoint(time: _player.position, name: "Mốc mới")));
            _saveCurrentFileData();
          })
      ),
      Expanded(child: ListView.builder(itemCount: markerPoints.length, itemBuilder: (context, i) => ListTile(
        dense: true,
        leading: Text("${markerPoints[i].time.inMinutes}:${(markerPoints[i].time.inSeconds % 60).toString().padLeft(2, '0')}", style: const TextStyle(color: Colors.orange)),
        title: TextFormField(initialValue: markerPoints[i].name, onChanged: (v) { markerPoints[i].name = v; _saveCurrentFileData(); }, decoration: const InputDecoration(border: InputBorder.none)),
        onTap: () => _player.seek(markerPoints[i].time),
      ))),
    ]);
  }

  Widget _buildLyricsList() {
    return Column(children: [
      TextButton.icon(onPressed: _importLyrics, icon: const Icon(Icons.upload), label: const Text("Nạp .txt")),
      Expanded(child: ListView.builder(itemCount: lyrics.length, itemBuilder: (context, i) => ListTile(
        dense: true,
        leading: Text("${lyrics[i].time.inMinutes}:${(lyrics[i].time.inSeconds % 60).toString().padLeft(2, '0')}", style: const TextStyle(color: Colors.cyanAccent)),
        title: TextFormField(initialValue: lyrics[i].text, onChanged: (v) { lyrics[i].text = v; _saveCurrentFileData(); }, decoration: const InputDecoration(border: InputBorder.none)),
        trailing: IconButton(icon: const Icon(Icons.timer), onPressed: () { setState(() => lyrics[i].time = _player.position); _saveCurrentFileData(); }),
        onTap: () => _player.seek(lyrics[i].time),
      ))),
    ]);
  }

  void _showModeMenu() {
    showModalBottomSheet(context: context, backgroundColor: Colors.grey[900], builder: (context) => Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.repeat), title: const Text("Vòng lặp"), onTap: () { setState(() => _currentMode = "Loop"); Navigator.pop(context); }),
      ListTile(leading: const Icon(Icons.list), title: const Text("Mục lục"), onTap: () { setState(() => _currentMode = "Mark"); Navigator.pop(context); }),
      ListTile(leading: const Icon(Icons.lyrics), title: const Text("Lời nhạc"), onTap: () { setState(() => _currentMode = "Lyrics"); Navigator.pop(context); }),
    ]));
  }

  Future<void> _importLyrics() async {
    FilePickerResult? r = await FilePicker.platform.pickFiles(type: FileType.any);
    if (r != null) {
      final content = await File(r.files.single.path!).readAsString();
      setState(() { lyrics = content.split('\n').where((l) => l.trim().isNotEmpty).map((l) => LyricLine(time: Duration.zero, text: l.trim())).toList(); _currentMode = "Lyrics"; });
      _saveCurrentFileData();
    }
  }

  Widget _buildLibraryTab() => Column(children: [
    const SizedBox(height: 20),
    ElevatedButton(onPressed: () async {
      FilePickerResult? r = await FilePicker.platform.pickFiles(type: FileType.audio);
      if (r != null) _playFile(r.files.single.name, r.files.single.path!);
    }, child: const Text("MỞ NHẠC")),
    Expanded(child: RecentFilesUI(recentFiles: recentFileNames, onFileTap: (i) => _playFile(recentFileNames[i], recentFilePaths[i]))),
  ]);
  // 1. Hàm cầu nối cho bộ điều khiển nhạc
  Widget _buildAudioControls() {
    return GlassAudioControls(
      isPlaying: isPlaying,
      onPlayPause: () {
        setState(() => isPlaying = !isPlaying);
        isPlaying ? _player.play() : _player.pause();
      },
      onSpeedChanged: (s) => _player.setSpeed(s),
      onPitchChanged: (p) => _player.setPitch(p),
      onSeekBack: () => _player.seek(_player.position - const Duration(seconds: 5)),
      onSeekForward: () => _player.seek(_player.position + const Duration(seconds: 5)),
    );
  }

  // 2. Hàm cầu nối cho bộ quản lý vòng lặp A-B
  Widget _buildLoopUI() {
    return LoopManagerUI(
      start: startPoint,
      end: endPoint,
      onSetA: () => setState(() => startPoint = _player.position),
      onSetB: () => setState(() => endPoint = _player.position),
      onClear: () => setState(() {
        startPoint = null;
        endPoint = null;
      }),
    );
  }

// Lưu ý: Hàm _buildLibraryTab bạn đã có ở cuối file rồi nên không cần dán lại.
}
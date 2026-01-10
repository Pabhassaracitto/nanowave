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

  Future<void> _loadRecentFiles() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      recentFileNames = prefs.getStringList('recentNames') ?? [];
      recentFilePaths = prefs.getStringList('recentPaths') ?? [];
    });
  }

  Future<void> _saveRecentFile(String name, String path) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> names = List.from(recentFileNames);
    List<String> paths = List.from(recentFilePaths);
    int idx = paths.indexOf(path);
    if (idx != -1) { names.removeAt(idx); paths.removeAt(idx); }
    names.insert(0, name); paths.insert(0, path);
    if (names.length > 8) { names.removeLast(); paths.removeLast(); }
    await prefs.setStringList('recentNames', names);
    await prefs.setStringList('recentPaths', paths);
    setState(() { recentFileNames = names; recentFilePaths = paths; });
  }

  Future<void> _playFile(String name, String path) async {
    try {
      setState(() {
        fileName = name;
        isPlaying = true;
        _currentTabIndex = 0;
        markers.clear();
      });
      await _player.setFilePath(path);
      await _waveController.preparePlayer(path: path, shouldExtractWaveform: true);
      await _saveRecentFile(name, path);
      _player.play();
    } catch (e) {
      debugPrint("Lỗi: $e");
    }
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result != null && result.files.single.path != null) {
      _playFile(result.files.single.name, result.files.single.path!);
    }
  }

  Widget _buildPlayerTab() {
    return Column(
      children: [
        const SizedBox(height: 20),

        Stack(
          alignment: Alignment.center,
          children: [
            WaveformDisplay(controller: _waveController),
            // Sửa lỗi spread operator và vẽ Marker
            if (_player.duration != null)
              ...markers.map((mark) {
                double ratio = mark.inMilliseconds / _player.duration!.inMilliseconds;
                return Positioned(
                  left: (MediaQuery.of(context).size.width * 0.8) * ratio + (MediaQuery.of(context).size.width * 0.1),
                  child: Container(width: 2, height: 60, color: Colors.orange),
                );
              }), // Đã bỏ .toList() thừa ở đây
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

        const Spacer(),

        // Hiển thị UI theo Mode
        if (_currentMode == "Loop")
          LoopManagerUI(
            start: startPoint, end: endPoint,
            onSetA: () => setState(() => startPoint = _player.position),
            onSetB: () => setState(() => endPoint = _player.position),
            onClear: () => setState(() { startPoint = null; endPoint = null; }),
          ),

        if (_currentMode == "Mark")
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => setState(() => markers.add(_player.position)),
                    icon: const Icon(Icons.location_on),
                    label: const Text("ĐÁNH DẤU"),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                      onPressed: () => setState(() => markers.clear()),
                      child: const Text("XÓA HẾT", style: TextStyle(color: Colors.white70))
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: markers.map((m) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InputChip(
                        label: Text("${m.inMinutes}:${(m.inSeconds % 60).toString().padLeft(2, '0')}"),
                        onPressed: () => _player.seek(m),
                        onDeleted: () => setState(() => markers.remove(m)),
                        deleteIconColor: Colors.white,
                        backgroundColor: Colors.orange.withOpacity(0.3),
                      ),
                    )).toList(),
                  ),
                ),
              )
            ],
          ),

        if (_currentMode == "Lyrics")
          const Center(child: Text("CHẾ ĐỘ LỜI NHẠC (Đang phát triển)", style: TextStyle(color: Colors.pinkAccent))),

        const SizedBox(height: 20),

        GlassAudioControls(
          isPlaying: isPlaying,
          onPlayPause: () { setState(() => isPlaying = !isPlaying); isPlaying ? _player.play() : _player.pause(); },
          onSpeedChanged: (s) => _player.setSpeed(s),
          onPitchChanged: (p) => _player.setPitch(p),
          onSeekBack: () => _player.seek(_player.position - const Duration(seconds: 5)),
          onSeekForward: () => _player.seek(_player.position + const Duration(seconds: 5)),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildLibraryTab() {
    return Column(
      children: [
        const SizedBox(height: 40),
        ElevatedButton.icon(
          onPressed: _pickFile,
          icon: const Icon(Icons.add),
          label: const Text("MỞ FILE NHẠC MỚI"),
          style: ElevatedButton.styleFrom(minimumSize: const Size(200, 50)),
        ),
        const SizedBox(height: 30),
        Expanded(
          child: RecentFilesUI(
            recentFiles: recentFileNames,
            onFileTap: (index) => _playFile(recentFileNames[index], recentFilePaths[index]),
          ),
        ),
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
          ListTile(
            leading: const Icon(Icons.repeat, color: Colors.cyanAccent),
            title: const Text("Chế độ Lặp đoạn (Loop)"),
            onTap: () { setState(() => _currentMode = "Loop"); Navigator.pop(context); },
          ),
          ListTile(
            leading: const Icon(Icons.location_on, color: Colors.orange),
            title: const Text("Chế độ Đánh dấu (Mark)"),
            onTap: () { setState(() => _currentMode = "Mark"); Navigator.pop(context); },
          ),
          ListTile(
            leading: const Icon(Icons.lyrics, color: Colors.pinkAccent),
            title: const Text("Chế độ Lời nhạc (Lyrics)"),
            onTap: () { setState(() => _currentMode = "Lyrics"); Navigator.pop(context); },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(fileName, style: const TextStyle(fontSize: 15)),
        backgroundColor: Colors.black,
        actions: [
          IconButton(
            icon: const Icon(Icons.grid_view_rounded, color: Colors.cyanAccent),
            onPressed: _showModeMenu,
          )
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Colors.black, Colors.blueGrey], begin: Alignment.bottom_center)
        ),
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
  void dispose() {
    _player.dispose();
    _waveController.dispose();
    super.dispose();
  }
}
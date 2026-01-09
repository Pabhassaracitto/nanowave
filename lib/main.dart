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

  @override
  void initState() {
    super.initState();
    _loadRecentFiles();

    _player.positionStream.listen((pos) {
      if (startPoint != null && endPoint != null && pos >= endPoint!) {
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

  // SỬA LỖI LOGIC LƯU TẠI ĐÂY
  Future<void> _saveRecentFile(String name, String path) async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Tạo bản sao mới hoàn toàn để xử lý tránh xung đột logic
    List<String> currentNames = List.from(recentFileNames);
    List<String> currentPaths = List.from(recentFilePaths);

    // 2. Nếu bài đã tồn tại, xóa nó ở vị trí cũ
    int existingIndex = currentPaths.indexOf(path);
    if (existingIndex != -1) {
      currentNames.removeAt(existingIndex);
      currentPaths.removeAt(existingIndex);
    }

    // 3. Chèn lên vị trí đầu tiên
    currentNames.insert(0, name);
    currentPaths.insert(0, path);

    // 4. Giới hạn danh sách (ví dụ 8 bài cho rộng rãi trên Tablet)
    if (currentNames.length > 8) {
      currentNames.removeLast();
      currentPaths.removeLast();
    }

    // 5. Lưu vào bộ nhớ máy
    await prefs.setStringList('recentNames', currentNames);
    await prefs.setStringList('recentPaths', currentPaths);

    // 6. Cập nhật lại biến State để giao diện thay đổi
    setState(() {
      recentFileNames = currentNames;
      recentFilePaths = currentPaths;
    });
  }

  // SỬA LỖI CÚ PHÁP VÀ ĐỒNG BỘ UI TẠI ĐÂY
  Future<void> _playFile(String name, String path) async {
    try {
      setState(() {
        fileName = name;
        isPlaying = true;
        startPoint = null;
        endPoint = null;
      });

      await _player.setFilePath(path);
      await _waveController.preparePlayer(path: path, shouldExtractWaveform: true);

      // Lưu file vào danh sách gần đây
      await _saveRecentFile(name, path);

      _player.play();
    } catch (e) {
      debugPrint("Lỗi phát nhạc: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Không thể mở file: $name")),
        ); // Đã thêm dấu đóng ngoặc bị thiếu
      }
    }
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result != null && result.files.single.path != null) {
      _playFile(result.files.single.name, result.files.single.path!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [Colors.blueGrey, Colors.black],
                begin: Alignment.topCenter
            )
        ),
        child: Column(
          children: [
            const SizedBox(height: 40),
            WaveformDisplay(controller: _waveController),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                fileName,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            const SizedBox(height: 10),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: StreamBuilder<Duration>(
                stream: _player.positionStream,
                builder: (context, snapshot) {
                  return ProgressBar(
                    progress: snapshot.data ?? Duration.zero,
                    buffered: _player.bufferedPosition,
                    total: _player.duration ?? Duration.zero,
                    onSeek: (duration) => _player.seek(duration),
                    progressBarColor: Colors.cyanAccent,
                    thumbColor: Colors.cyanAccent,
                  );
                },
              ),
            ),

            const Spacer(),

            // HIỂN THỊ DANH SÁCH GẦN ĐÂY
            RecentFilesUI(
              recentFiles: recentFileNames,
              onFileTap: (index) => _playFile(recentFileNames[index], recentFilePaths[index]),
            ),

            const SizedBox(height: 20),

            LoopManagerUI(
              start: startPoint,
              end: endPoint,
              onSetA: () => setState(() => startPoint = _player.position),
              onSetB: () => setState(() => endPoint = _player.position),
              onClear: () => setState(() { startPoint = null; endPoint = null; }),
            ),

            const SizedBox(height: 20),

            GlassAudioControls(
              isPlaying: isPlaying,
              onPlayPause: () {
                setState(() => isPlaying = !isPlaying);
                isPlaying ? _player.play() : _player.pause();
              },
              onSpeedChanged: (s) => _player.setSpeed(s),
              onPitchChanged: (p) => _player.setPitch(p),
              // LOGIC TUA NHẠC:
              onSeekBack: () {
                final currentPos = _player.position;
                _player.seek(currentPos - const Duration(seconds: 5));
              },
              onSeekForward: () {
                final currentPos = _player.position;
                _player.seek(currentPos + const Duration(seconds: 5));
              },
            ),

            const SizedBox(height: 30),

            ElevatedButton.icon(
              onPressed: _pickFile,
              icon: const Icon(Icons.music_note),
              label: const Text("MỞ FILE MỚI"),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent.withOpacity(0.3),
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15)
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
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
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

void main() => runApp(const SesliStickerApp());

class SesliStickerApp extends StatelessWidget {
  const SesliStickerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sesli Sticker Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF7C5CFF),
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF10111A),
        cardTheme: const CardThemeData(color: Color(0xFF1B1D2B), elevation: 0),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF10111A), foregroundColor: Colors.white),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

enum AudioMode { original, record, file }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const double maxLen = 10; // saniye

  final _recorder = AudioRecorder();

  File? _video;
  VideoPlayerController? _vc;
  double _duration = 0;
  double _start = 0;
  double _length = 6;

  AudioMode _mode = AudioMode.original;
  String? _audioPath;
  bool _recording = false;

  bool _busy = false;
  String? _outPath;
  VideoPlayerController? _rc;

  @override
  void dispose() {
    _vc?.dispose();
    _rc?.dispose();
    _recorder.dispose();
    super.dispose();
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  // ---------- 1) Video seç ----------
  Future<void> _pickVideo() async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (x == null) return;

    await _vc?.dispose();
    await _rc?.dispose();
    _rc = null;
    _outPath = null;

    final c = VideoPlayerController.file(File(x.path));
    await c.initialize();
    c.setLooping(true);
    c.setVolume(_mode == AudioMode.original ? 1 : 0);
    c.play();

    final d = c.value.duration.inMilliseconds / 1000.0;
    setState(() {
      _video = File(x.path);
      _vc = c;
      _duration = d;
      _length = d < 6 ? d : 6;
      _start = 0;
    });
  }

  // ---------- 2) Ses seçenekleri ----------
  void _setMode(AudioMode m) {
    setState(() {
      _mode = m;
      _outPath = null;
    });
    _vc?.setVolume(m == AudioMode.original ? 1 : 0);
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      final p = await _recorder.stop();
      setState(() {
        _recording = false;
        _audioPath = p;
      });
      return;
    }
    if (!await _recorder.hasPermission()) {
      _msg('Mikrofon izni gerekli.');
      return;
    }
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/kayit_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    setState(() => _recording = true);
  }

  Future<void> _pickAudioFile() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.audio);
    final p = r?.files.single.path;
    if (p == null) return;
    setState(() {
      _audioPath = p;
      _outPath = null;
    });
  }

  // ---------- 3) Dışa aktar (video + ses birleştir) ----------
  Future<void> _export() async {
    if (_video == null) {
      _msg('Önce bir video seç.');
      return;
    }
    if (_mode != AudioMode.original && _audioPath == null) {
      _msg('Önce bir ses kaydet veya ses dosyası seç.');
      return;
    }

    setState(() => _busy = true);
    _vc?.pause();

    final dir = await getTemporaryDirectory();
    final out =
        '${dir.path}/sticker_${DateTime.now().millisecondsSinceEpoch}.mp4';
    final ss = _start.toStringAsFixed(2);
    final t = _length.toStringAsFixed(2);
    final inV = _video!.path;

    const enc = '-vf scale=512:-2 -r 24 -c:v libx264 -preset veryfast '
        '-crf 30 -pix_fmt yuv420p -c:a aac -b:a 96k -movflags +faststart';

    final String cmd;
    if (_mode == AudioMode.original) {
      cmd = '-y -ss $ss -t $t -i "$inV" $enc "$out"';
    } else {
      cmd = '-y -ss $ss -t $t -i "$inV" -i "$_audioPath" '
          '-map 0:v:0 -map 1:a:0 $enc -shortest "$out"';
    }

    final session = await FFmpegKit.execute(cmd);
    final rc = await session.getReturnCode();

    if (!ReturnCode.isSuccess(rc)) {
      setState(() => _busy = false);
      _msg('Dışa aktarma başarısız oldu.');
      return;
    }

    await _rc?.dispose();
    final c = VideoPlayerController.file(File(out));
    await c.initialize();
    c.setLooping(true);
    c.play();

    setState(() {
      _busy = false;
      _outPath = out;
      _rc = c;
    });
  }

  // ---------- 4) WhatsApp'a aktar ----------
  Future<void> _share() async {
    if (_outPath == null) return;
    await Share.shareXFiles(
      [XFile(_outPath!, mimeType: 'video/mp4')],
      text: 'Sesli sticker',
    );
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sesli Sticker Studio', style: TextStyle(fontWeight: FontWeight.w800)), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section('1. Video seç', [
            if (_vc != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: _vc!.value.aspectRatio,
                  child: VideoPlayer(_vc!),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _pickVideo,
              icon: const Icon(Icons.video_library),
              label: Text(_video == null ? 'Galeriden video seç' : 'Değiştir'),
            ),
          ]),
          if (_video != null) ...[
            _section('2. Kırp (en fazla ${maxLen.toInt()} sn)', [
              Text('Başlangıç: ${_start.toStringAsFixed(1)} sn'),
              Slider(
                value: _start.clamp(0, (_duration - _length).clamp(0, _duration)),
                min: 0,
                max: (_duration - _length).clamp(0.1, _duration),
                onChanged: (v) => setState(() {
                  _start = v;
                  _outPath = null;
                }),
              ),
              Text('Uzunluk: ${_length.toStringAsFixed(1)} sn'),
              Slider(
                value: _length,
                min: 1,
                max: _duration < maxLen ? (_duration < 1.1 ? 1.1 : _duration) : maxLen,
                onChanged: (v) => setState(() {
                  _length = v;
                  if (_start > _duration - _length) {
                    _start = (_duration - _length).clamp(0, _duration);
                  }
                  _outPath = null;
                }),
              ),
            ]),
            _section('3. Ses', [
              SegmentedButton<AudioMode>(
                segments: const [
                  ButtonSegment(
                      value: AudioMode.original,
                      label: Text('Orijinal'),
                      icon: Icon(Icons.volume_up)),
                  ButtonSegment(
                      value: AudioMode.record,
                      label: Text('Seslendir'),
                      icon: Icon(Icons.mic)),
                  ButtonSegment(
                      value: AudioMode.file,
                      label: Text('Dosya'),
                      icon: Icon(Icons.audio_file)),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => _setMode(s.first),
              ),
              const SizedBox(height: 12),
              if (_mode == AudioMode.record)
                FilledButton.tonalIcon(
                  onPressed: _toggleRecord,
                  icon: Icon(_recording ? Icons.stop : Icons.fiber_manual_record),
                  label: Text(_recording ? 'Kaydı durdur' : 'Kayda başla'),
                ),
              if (_mode == AudioMode.file)
                FilledButton.tonalIcon(
                  onPressed: _pickAudioFile,
                  icon: const Icon(Icons.folder_open),
                  label: const Text('Ses dosyası seç'),
                ),
              if (_mode != AudioMode.original && _audioPath != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Seçili ses: ${_audioPath!.split('/').last}',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ]),
            _section('4. Hazırla ve gönder', [
              FilledButton.icon(
                onPressed: _busy ? null : _export,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.movie_creation),
                label: Text(_busy ? 'Hazırlanıyor...' : 'Sticker videosunu hazırla'),
              ),
              if (_rc != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: _rc!.value.aspectRatio,
                    child: VideoPlayer(_rc!),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _share,
                  icon: const Icon(Icons.share),
                  label: const Text('WhatsApp\'a aktar'),
                ),
                const SizedBox(height: 8),
                Text(
                  'WhatsApp\'ta: sohbet > çıkartma simgesi > Çıkartma oluştur > '
                  'bu videoyu seç. Ses butonunun görünmesi için WhatsApp\'ın '
                  'güncel olması gerekir.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ]),
          ],
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

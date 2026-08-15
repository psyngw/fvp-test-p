import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:fvp/fvp.dart' as fvp;

/// 远端网络视频源。优先播放；不可达时回退到本地 asset。
const String kNetworkVideoUrl = 'http://192.168.5.83:8000/alpha_test.webm';

/// 本地兜底视频（透明背景 + 红色方块 VP9 Alpha WebM）。
const String kAssetVideoPath = 'assets/alpha_test.webm';

/// 网络初始化超时，避免无网络时长时间转圈。
const Duration kNetworkTimeout = Duration(seconds: 8);

void main() {
  // 让 video_player 使用 FVP 后端。
  fvp.registerWith();

  runApp(const FvpAlphaTestApp());
}

class FvpAlphaTestApp extends StatelessWidget {
  const FvpAlphaTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FVP Alpha Test',
      theme: ThemeData.dark(),
      home: const FvpAlphaTestPage(),
    );
  }
}

class FvpAlphaTestPage extends StatefulWidget {
  const FvpAlphaTestPage({super.key});

  @override
  State<FvpAlphaTestPage> createState() => _FvpAlphaTestPageState();
}

class _FvpAlphaTestPageState extends State<FvpAlphaTestPage> {
  VideoPlayerController? _controller;
  bool _ready = false;
  String? _error;
  String _source = '';

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    // 先尝试网络视频，失败再回退到本地 asset。
    final controller =
        await _tryPlaySource('network', VideoPlayerController.networkUrl(
          Uri.parse(kNetworkVideoUrl),
        )) ??
        await _tryPlaySource('asset', VideoPlayerController.asset(
          kAssetVideoPath,
        ));

    if (controller == null) {
      // 两个源都失败。
      if (mounted) {
        setState(() {
          _error = '两个视频源都初始化失败，详见控制台日志。';
        });
      }
      return;
    }

    _controller = controller;
    await _controller!.setLooping(true);
    await _controller!.play();

    if (mounted) {
      setState(() {
        _ready = true;
      });
    }
  }

  /// 尝试初始化某个源，成功返回 controller，失败返回 null 并打印日志。
  Future<VideoPlayerController?> _tryPlaySource(
    String name,
    VideoPlayerController controller,
  ) async {
    debugPrint('[FVP Alpha Test] 尝试视频源: $name');
    try {
      await controller.initialize().timeout(kNetworkTimeout);
      debugPrint('[FVP Alpha Test] 视频源成功: $name');
      _source = name;
      return controller;
    } catch (e) {
      debugPrint('[FVP Alpha Test] 视频源失败: $name -> $e');
      await controller.dispose();
      return null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue,
      appBar: AppBar(
        title: const Text('FVP Alpha Test'),
      ),
      body: Center(
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '播放失败：\n\n$_error',
          style: const TextStyle(fontSize: 16),
        ),
      );
    }

    if (!_ready || _controller == null) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('加载中…'),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: _controller!.value.aspectRatio,
          child: VideoPlayer(_controller!),
        ),
        const SizedBox(height: 12),
        Text('视频源: $_source', style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

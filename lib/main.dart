import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const AnaEkran(),
    ));

class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key});
  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  List<String> liste = [], favs = [];
  bool sadeceFav = false;
  Timer? sayac;

  @override
  void initState() {
    super.initState();
    baslat();
  }

  Future<void> baslat() async {
    await [Permission.storage, Permission.audio, Permission.videos].request();
    final p = await SharedPreferences.getInstance();
    setState(() {
      liste = p.getStringList('liste') ?? [];
      favs = p.getStringList('favs') ?? [];
    });
  }

  Future<void> kaydet() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('liste', liste);
    await p.setStringList('favs', favs);
  }

  Future<void> ekle() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.media, allowMultiple: true);
    if (r != null) {
      setState(() {
        for (var f in r.files) {
          if (f.path != null && !liste.contains(f.path!)) liste.add(f.path!);
        }
      });
      kaydet();
    }
  }

  void adDegistir(String yol) {
    final f = File(yol);
    final ad = yol.split('/').last;
    final uz = ad.contains('.') ? '.${ad.split('.').last}' : '';
    final c = TextEditingController(text: ad.replaceAll(uz, ''));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adını Değiştir'),
        content: TextField(controller: c),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () async {
              if (c.text.trim().isNotEmpty) {
                final yeni = '${f.parent.path}/${c.text.trim()}$uz';
                try {
                  await f.rename(yeni);
                  setState(() {
                    liste[liste.indexOf(yol)] = yeni;
                    if (favs.contains(yol)) {
                      favs.remove(yol);
                      favs.add(yeni);
                    }
                  });
                  kaydet();
                } catch (_) {}
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  void zamanlayici() {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Kapanma Saati (Dakika)'),
        children: [10, 20, 30, 45, 60]
            .map((dk) => SimpleDialogOption(
                  onPressed: () {
                    sayac?.cancel();
                    sayac = Timer(Duration(minutes: dk), () => SystemNavigator.pop());
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$dk dk sonra kapanacak')));
                  },
                  child: Text('$dk Dakika'),
                ))
            .toList(),
      ),
    );
  }

  bool vidMi(String y) => ['.mp4', '.mkv', '.avi', '.mov'].any((e) => y.toLowerCase().endsWith(e));

  @override
  Widget build(BuildContext context) {
    final goster = sadeceFav ? liste.where((y) => favs.contains(y)).toList() : liste;
    return Scaffold(
      appBar: AppBar(
        title: Text(sadeceFav ? 'Favorilerim' : 'Medya Çalar'),
        actions: [
          IconButton(icon: const Icon(Icons.timer), onPressed: zamanlayici),
          IconButton(
            icon: Icon(sadeceFav ? Icons.favorite : Icons.favorite_border, color: Colors.red),
            onPressed: () => setState(() => sadeceFav = !sadeceFav),
          ),
        ],
      ),
      body: goster.isEmpty
          ? const Center(child: Text('Sağ alttan + butonuna basıp müzik veya video ekle'))
          : ListView.builder(
              itemCount: goster.length,
              itemBuilder: (_, i) {
                final y = goster[i];
                final fav = favs.contains(y);
                return ListTile(
                  leading: Icon(vidMi(y) ? Icons.movie : Icons.music_note),
                  title: Text(y.split('/').last, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: Colors.red),
                      onPressed: () {
                        setState(() => fav ? favs.remove(y) : favs.add(y));
                        kaydet();
                      },
                    ),
                    IconButton(icon: const Icon(Icons.edit), onPressed: () => adDegistir(y)),
                  ]),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => vidMi(y) ? VidEkran(yol: y) : SesEkran(yol: y)),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(onPressed: ekle, child: const Icon(Icons.add)),
    );
  }
}

class SesEkran extends StatefulWidget {
  final String yol;
  const SesEkran({super.key, required this.yol});
  @override
  State<SesEkran> createState() => _SesEkranState();
}

class _SesEkranState extends State<SesEkran> {
  final p = AudioPlayer();
  bool caliyor = true;
  Duration top = Duration.zero, kon = Duration.zero;
  RangeValues kirp = const RangeValues(0, 1);
  bool kirpAktif = false;

  @override
  void initState() {
    super.initState();
    p.setSourceDeviceFile(widget.yol);
    p.resume();
    p.onDurationChanged.listen((d) => setState(() {
          top = d;
          kirp = RangeValues(0, d.inSeconds.toDouble().clamp(1, 99999));
        }));
    p.onPositionChanged.listen((c) {
      setState(() => kon = c);
      if (kirpAktif && c.inSeconds >= kirp.end) p.seek(Duration(seconds: kirp.start.toInt()));
    });
  }

  @override
  void dispose() {
    p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final max = top.inSeconds.toDouble() > 0 ? top.inSeconds.toDouble() : 1.0;
    return Scaffold(
      appBar: AppBar(title: const Text('Müzik Çalar & Kırpıcı')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(widget.yol.split('/').last, textAlign: TextAlign.center),
          Slider(
            max: max,
            value: kon.inSeconds.toDouble().clamp(0, max),
            onChanged: (v) => p.seek(Duration(seconds: v.toInt())),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(icon: const Icon(Icons.replay_10), onPressed: () => p.seek(Duration(seconds: (kon.inSeconds - 10).clamp(0, max.toInt())))),
            IconButton(
              iconSize: 56,
              icon: Icon(caliyor ? Icons.pause_circle : Icons.play_circle),
              onPressed: () {
                caliyor ? p.pause() : p.resume();
                setState(() => caliyor = !caliyor);
              },
            ),
            IconButton(icon: const Icon(Icons.forward_10), onPressed: () => p.seek(Duration(seconds: (kon.inSeconds + 10).clamp(0, max.toInt())))),
          ]),
          SwitchListTile(
            title: Text('Kırpma Çal (${kirp.start.toInt()}s - ${kirp.end.toInt()}s)'),
            value: kirpAktif,
            onChanged: (v) {
              setState(() => kirpAktif = v);
              if (v) p.seek(Duration(seconds: kirp.start.toInt()));
            },
          ),
          RangeSlider(
            max: max,
            values: RangeValues(kirp.start.clamp(0, max), kirp.end.clamp(0, max)),
            onChanged: (v) => setState(() => kirp = v),
          ),
        ]),
      ),
    );
  }
}

class VidEkran extends StatefulWidget {
  final String yol;
  const VidEkran({super.key, required this.yol});
  @override
  State<VidEkran> createState() => _VidEkranState();
}

class _VidEkranState extends State<VidEkran> {
  late VideoPlayerController c;
  @override
  void initState() {
    super.initState();
    c = VideoPlayerController.file(File(widget.yol))..initialize().then((_) => setState(() => c.play()));
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.yol.split('/').last)),
      body: Center(
        child: c.value.isInitialized
            ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
                VideoProgressIndicator(c, allowScrubbing: true),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(icon: const Icon(Icons.replay_10), onPressed: () => c.seekTo(c.value.position - const Duration(seconds: 10))),
                  IconButton(
                    iconSize: 48,
                    icon: Icon(c.value.isPlaying ? Icons.pause : Icons.play_arrow),
                    onPressed: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
                  ),
                  IconButton(icon: const Icon(Icons.forward_10), onPressed: () => c.seekTo(c.value.position + const Duration(seconds: 10))),
                ]),
              ])
            : const CircularProgressIndicator(),
      ),

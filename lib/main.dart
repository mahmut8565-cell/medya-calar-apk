import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MedyaCalarApp());
}

class MedyaCalarApp extends StatelessWidget {
  const MedyaCalarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Medya Çalar',
      theme: ThemeData.dark().copyWith(
        primaryColor: Colors.deepPurple,
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: const AnaEkran(),
    );
  }
}

class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key});

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  List<String> medyaYollari = [];
  List<String> favoriler = [];
  bool sadeceFavoriler = false;
  Timer? uykuZamanlayici;

  @override
  void initState() {
    super.initState();
    izinIsteVeYukle();
  }

  Future<void> izinIsteVeYukle() async {
    await [
      Permission.storage,
      Permission.audio,
      Permission.videos,
    ].request();

    final prefs = await SharedPreferences.getInstance();
    setState(() {
      medyaYollari = prefs.getStringList('medyalar') ?? [];
      favoriler = prefs.getStringList('favoriler') ?? [];
    });
  }

  Future<void> listeyiKaydet() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('medyalar', medyaYollari);
    await prefs.setStringList('favoriler', favoriler);
  }

  Future<void> dosyaSec() async {
    final sonuc = await FilePicker.pickFiles(
      type: FileType.media,
      allowMultiple: true,
    );

    if (sonuc != null) {
      setState(() {
        for (var dosya in sonuc.files) {
          if (dosya.path != null && !medyaYollari.contains(dosya.path!)) {
            medyaYollari.add(dosya.path!);
          }
        }
      });
      listeyiKaydet();
    }
  }

  void isimDegistir(String eskiYol) {
    File eskiDosya = File(eskiYol);
    String klasor = eskiDosya.parent.path;
    String dosyaAdi = eskiYol.split('/').last;
    String uzanti = dosyaAdi.contains('.') ? '.${dosyaAdi.split('.').last}' : '';
    String safIsim = dosyaAdi.replaceAll(uzanti, '');

    TextEditingController kontrolcu = TextEditingController(text: safIsim);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adını Değiştir'),
        content: TextField(
          controller: kontrolcu,
          decoration: const InputDecoration(hintText: 'Yeni isim yazın'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (kontrolcu.text.trim().isNotEmpty) {
                String yeniYol = '$klasor/${kontrolcu.text.trim()}$uzanti';
                try {
                  await eskiDosya.rename(yeniYol);
                  setState(() {
                    int anaIndex = medyaYollari.indexOf(eskiYol);
                    if (anaIndex != -1) medyaYollari[anaIndex] = yeniYol;
                    if (favoriler.contains(eskiYol)) {
                      favoriler.remove(eskiYol);
                      favoriler.add(yeniYol);
                    }
                  });
                  listeyiKaydet();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Dosya adı değiştirilemedi.')),
                    );
                  }
                }
              }
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  void uykuSayaciAyarla() {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Uyku Zamanlayıcısı (Kapanma Süresi)'),
        children: [10, 20, 30, 45, 60].map((dakika) {
          return SimpleDialogOption(
            onPressed: () {
              uykuZamanlayici?.cancel();
              uykuZamanlayici = Timer(Duration(minutes: dakika), () {
                SystemNavigator.pop();
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$dakika dakika sonra uygulama kapanacak.')),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('$dakika Dakika Sonra Kapat'),
            ),
          );
        }).toList(),
      ),
    );
  }

  bool videoMu(String yol) {
    final u = yol.toLowerCase();
    return u.endsWith('.mp4') || u.endsWith('.mkv') || u.endsWith('.avi') || u.endsWith('.mov');
  }

  @override
  Widget build(BuildContext context) {
    List<String> gosterilecekListe = sadeceFavoriler
        ? medyaYollari.where((yol) => favoriler.contains(yol)).toList()
        : medyaYollari;

    return Scaffold(
      appBar: AppBar(
        title: Text(sadeceFavoriler ? 'Favorilerim' : 'Müzik & Video Çalar'),
        actions: [
          IconButton(
            icon: const Icon(Icons.timer),
            tooltip: 'Kapanma Saati',
            onPressed: uykuSayaciAyarla,
          ),
          IconButton(
            icon: Icon(sadeceFavoriler ? Icons.favorite : Icons.favorite_border, color: Colors.red),
            tooltip: 'Favorileri Göster',
            onPressed: () => setState(() => sadeceFavoriler = !sadeceFavoriler),
          ),
        ],
      ),
      body: gosterilecekListe.isEmpty
          ? const Center(
              child: Text(
                'Henüz dosya yok.\nSağ alttaki + butonuna basıp müzik veya video ekle!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            )
          : ListView.builder(
              itemCount: gosterilecekListe.length,
              itemBuilder: (context, index) {
                String yol = gosterilecekListe[index];
                String ad = yol.split('/').last;
                bool fav = favoriler.contains(yol);
                bool isVid = videoMu(yol);

                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: ListTile(
                    leading: Icon(
                      isVid ? Icons.video_library : Icons.music_note,
                      color: isVid ? Colors.orange : Colors.blueAccent,
                      size: 32,
                    ),
                    title: Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: Colors.red),
                          onPressed: () {
                            setState(() {
                              fav ? favoriler.remove(yol) : favoriler.add(yol);
                            });
                            listeyiKaydet();
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => isimDegistir(yol),
                        ),
                      ],
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => isVid
                              ? VideoOynaticiEkrani(dosyaYolu: yol)
                              : MuzikOynaticiEkrani(dosyaYolu: yol),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: dosyaSec,
        icon: const Icon(Icons.add),
        label: const Text('Medya Ekle'),
      ),
    );
  }
}

class MuzikOynaticiEkrani extends StatefulWidget {
  final String dosyaYolu;
  const MuzikOynaticiEkrani({super.key, required this.dosyaYolu});

  @override
  State<MuzikOynaticiEkrani> createState() => _MuzikOynaticiEkraniState();
}

class _MuzikOynaticiEkraniState extends State<MuzikOynaticiEkrani> {
  final AudioPlayer oynatici = AudioPlayer();
  bool oynuyor = false;
  Duration toplamSure = Duration.zero;
  Duration suankiKonum = Duration.zero;
  RangeValues kirpmaAraligi = const RangeValues(0, 100);
  bool kirpmaAktif = false;

  @override
  void initState() {
    super.initState();
    oynatici.setSourceDeviceFile(widget.dosyaYolu);
    oynatici.resume();
    oynuyor = true;

    oynatici.onDurationChanged.listen((d) {
      setState(() {
        toplamSure = d;
        kirpmaAraligi = RangeValues(0, d.inSeconds.toDouble());
      });
    });

    oynatici.onPositionChanged.listen((p) {
      setState(() => suankiKonum = p);
      if (kirpmaAktif && p.inSeconds >= kirpmaAraligi.end) {
        oynatici.seek(Duration(seconds: kirpmaAraligi.start.toInt()));
      }
    });
  }

  @override
  void dispose() {
    oynatici.dispose();
    super.dispose();
  }

  String sureFormatla(Duration d) {
    String ikiHane(int n) => n.toString().padLeft(2, '0');
    String dk = ikiHane(d.inMinutes.remainder(60));
    String sn = ikiHane(d.inSeconds.remainder(60));
    return '$dk:$sn';
  }

  @override
  Widget build(BuildContext context) {

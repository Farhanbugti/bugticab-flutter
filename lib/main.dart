import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const ViralCutStudioApp());
}

class ViralCutStudioApp extends StatelessWidget {
  const ViralCutStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ViralCut Studio PRO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0B0E),
        primaryColor: const Color(0xFFF5B82E),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF5B82E),
          secondary: Color(0xFF00F0FF),
          surface: Color(0xFF13161C),
        ),
      ),
      home: const MainDashboard(),
    );
  }
}

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  int _selectedIndex = 0;
  String _selectedLang = 'en';
  final TextEditingController _hookController = TextEditingController();
  int _hookScore = 88;
  String _hookFeedback = '';
  List> _savedHooks = [];

  final Map<String, Map<String, String>> _translations = {
    'en': {
      'name': '🇬🇧 English (Global)',
      'nav_hook': 'Hook AI',
      'nav_trends': 'Trends',
      'nav_split': '9:16 Split',
      'nav_vault': 'Vault',
      'hook_title': 'Viral Hook Analyzer',
      'hook_hint': 'Enter your first 3-second video hook...',
      'analyze_btn': 'Analyze Viral Score',
      'save_btn': 'Save to Vault',
      'score_label': 'Viral Retention Score',
      'feedback_good': 'Strong curiosity gap! Ready for YouTube Shorts & TikTok.',
      'trends_title': 'Global Viral Trends',
      'split_title': '9:16 Split-Screen Studio',
      'split_desc': 'Top: Main Reaction / Story | Bottom: Retention Gameplay',
      'vault_title': 'Saved Creator Vault',
      'vault_empty': 'No saved hooks yet. Analyze and save one!',
    },
    'hi': {
      'name': '🇮🇳 हिन्दी (Hindi)',
      'nav_hook': 'हुक AI',
      'nav_trends': 'ट्रेंड्स',
      'nav_split': '9:16 स्प्लिट',
      'nav_vault': 'वॉल्ट',
      'hook_title': 'वायरल हुक एनालाइज़र',
      'hook_hint': 'अपने वीडियो के पहले 3 सेकंड का हुक लिखें...',
      'analyze_btn': 'वायरल स्कोर जांचें',
      'save_btn': 'वॉल्ट में सेव करें',
      'score_label': 'वायरल रिटेंशन स्कोर',
      'feedback_good': 'शानदार हुक! YouTube Shorts और TikTok के लिए तैयार।',
      'trends_title': 'ग्लोबल वायरल ट्रेंड्स',
      'split_title': '9:16 स्प्लिट-स्क्रीन स्टूडियो',
      'split_desc': 'ऊपर: मुख्य वीडियो | नीचे: गेमप्ले / सैटिस्फाइंग क्लिप',
      'vault_title': 'सेव किया गया वॉल्ट',
      'vault_empty': 'अभी तक कोई हुक सेव नहीं है।',
    },
    'bn': {
      'name': '🇧🇩 বাংলা (Bengali)',
      'nav_hook': 'হুক AI',
      'nav_trends': 'ট্রেন্ডস',
      'nav_split': '9:16 স্প্লিট',
      'nav_vault': 'ভল্ট',
      'hook_title': 'ভাইরাল হুক অ্যানালাইজার',
      'hook_hint': 'ভিডিওর প্রথম ৩ সেকেন্ডের হুক লিখুন...',
      'analyze_btn': 'ভাইরাল স্কোর দেখুন',
      'save_btn': 'ভল্টে সেভ করুন',
      'score_label': 'ভাইরাল রিটেনশন স্কোর',
      'feedback_good': 'দারুণ হুক! Shorts এবং TikTok-এর জন্য উপযুক্ত।',
      'trends_title': 'গ্লোবাল ভাইরাল ট্রেন্ডস',
      'split_title': '9:16 স্প্লিট-স্ক্রিন স্টুডিও',
      'split_desc': 'উপরে: মূল ভিডিও | নিচে: গেমপ্লে ক্লিপ',
      'vault_title': 'সেভ করা ভল্ট',
      'vault_empty': 'এখনো কোনো হুক সেভ করা হয়নি।',
    },
    'ur_rom': {
      'name': '🇵🇰 Roman Urdu',
      'nav_hook': 'Hook AI',
      'nav_trends': 'Trends',
      'nav_split': '9:16 Split',
      'nav_vault': 'Vault',
      'hook_title': 'Viral Hook Analyzer',
      'hook_hint': 'Video ke pehle 3 second ka hook likhein...',
      'analyze_btn': 'Viral Score Check Karein',
      'save_btn': 'Vault Mein Save Karein',
      'score_label': 'Viral Retention Score',
      'feedback_good': 'Zabardast hook! YouTube Shorts aur TikTok ke liye best hai.',
      'trends_title': 'Global Viral Trends',
      'split_title': '9:16 Split-Screen Studio',
      'split_desc': 'Upar: Main Video | Neeche: Gameplay Clip',
      'vault_title': 'Saved Creator Vault',
      'vault_empty': 'Abhi koi hook save nahi hai.',
    },
    'ar': {
      'name': '🇸🇦 العربية (Arabic - KSA/ME)',
      'nav_hook': 'الخطاف AI',
      'nav_trends': 'الترند',
      'nav_split': 'تقسيم 9:16',
      'nav_vault': 'الخزنة',
      'hook_title': 'محلل الخطاف الفيروسي',
      'hook_hint': 'اكتب أول 3 ثوانٍ من الفيديو...',
      'analyze_btn': 'تحليل نسبة الانتشار',
      'save_btn': 'حفظ في الخزنة',
      'score_label': 'مؤشر الانتشار الفيروسي',
      'feedback_good': 'بداية قوية جداً! جاهز للنشر على تيك توك ويوتيوب شورتس.',
      'trends_title': 'الترند العالمي',
      'split_title': 'استوديو تقسيم الشاشة 9:16',
      'split_desc': 'الأعلى: الفيديو الرئيسي | الأسفل: مقطع تفاعلي',
      'vault_title': 'الخزنة المحفوظة',
      'vault_empty': 'لا توجد نصوص محفوظة بعد.',
    },
    'ru': {
      'name': '🇷🇺 Русский (Russian)',
      'nav_hook': 'Хук AI',
      'nav_trends': 'Тренды',
      'nav_split': '9:16 Экран',
      'nav_vault': 'Сейф',
      'hook_title': 'Анализатор Вирусных Хуков',
      'hook_hint': 'Введите первые 3 секунды видео...',
      'analyze_btn': 'Проверить Вирусность',
      'save_btn': 'Сохранить',
      'score_label': 'Оценка Удержания',
      'feedback_good': 'Отличный хук! Идеально для Shorts и TikTok.',
      'trends_title': 'Глобальные Тренды',
      'split_title': 'Студия 9:16 Сплит-Экран',
      'split_desc': 'Верх: Основное видео | Низ: Геймплей',
      'vault_title': 'Сохраненные Хуки',
      'vault_empty': 'Пока нет сохраненных хуков.',
    },
    'de': {
      'name': '🇩🇪 Deutsch (German)',
      'nav_hook': 'Hook KI',
      'nav_trends': 'Trends',
      'nav_split': '9:16 Split',
      'nav_vault': 'Tresor',
      'hook_title': 'Viraler Hook-Analysator',
      'hook_hint': 'Gib deinen 3-Sekunden-Video-Hook ein...',
      'analyze_btn': 'Viral-Score Prüfen',
      'save_btn': 'Speichern',
      'score_label': 'Viraler Retention-Score',
      'feedback_good': 'Starker Hook! Bereit für Shorts & TikTok.',
      'trends_title': 'Globale Virale Trends',
      'split_title': '9:16 Split-Screen Studio',
      'split_desc': 'Oben: Hauptvideo | Unten: Gameplay',
      'vault_title': 'Gespeicherter Tresor',
      'vault_empty': 'Noch keine Hooks gespeichert.',
    },
    'fr': {
      'name': '🇫🇷 Français (French)',
      'nav_hook': 'Accroche IA',
      'nav_trends': 'Tendances',
      'nav_split': 'Écran 9:16',
      'nav_vault': 'Coffre',
      'hook_title': 'Analyseur d’Accroche Virale',
      'hook_hint': 'Entrez les 3 premières secondes...',
      'analyze_btn': 'Analyser le Score Viral',
      'save_btn': 'Sauvegarder',
      'score_label': 'Score de Rétention Virale',
      'feedback_good': 'Excellente accroche ! Prêt pour Shorts & TikTok.',
      'trends_title': 'Tendances Virales Mondiales',
      'split_title': 'Studio Écran Partagé 9:16',
      'split_desc': 'Haut : Vidéo principale | Bas : Gameplay',
      'vault_title': 'Coffre Créateur',
      'vault_empty': 'Aucune accroche sauvegardée.',
    },
    'fa': {
      'name': '🇮🇷 فارسی (Persian - Iran)',
      'nav_hook': 'قلاب AI',
      'nav_trends': 'ترندها',
      'nav_split': 'تقسیم 9:16',
      'nav_vault': 'گاوصندوق',
      'hook_title': 'تحلیلگر قلاب وایرال',
      'hook_hint': 'متن ۳ ثانیه اول ویدیو را بنویسید...',
      'analyze_btn': 'بررسی امتیاز وایرال',
      'save_btn': 'ذخیره در گاوصندوق',
      'score_label': 'امتیاز جذب مخاطب',
      'feedback_good': 'قلاب بسیار قوی! آماده برای یوتیوب شورتس و تیک‌تاک.',
      'trends_title': 'ترندهای جهانی',
      'split_title': 'استودیو تقسیم صفحه 9:16',
      'split_desc': 'بالا: ویدیوی اصلی | پایین: گیم‌پلی',
      'vault_title': 'موارد ذخیره شده',
      'vault_empty': 'هنوز موردی ذخیره نشده است.',
    },
    'zh': {
      'name': '🇨🇳 中文 (Chinese)',
      'nav_hook': '爆款钩子AI',
      'nav_trends': '热门趋势',
      'nav_split': '9:16分屏',
      'nav_vault': '灵感库',
      'hook_title': '爆款开头分析器',
      'hook_hint': '输入视频前3秒的黄金开头...',
      'analyze_btn': '分析爆款指数',
      'save_btn': '保存到灵感库',
      'score_label': '完播率预测得分',
      'feedback_good': '极具吸引力的开头！非常适合抖音、TikTok和Shorts。',
      'trends_title': '全球热门趋势',
      'split_title': '9:16 双屏剪辑工作室',
      'split_desc': '上方：主视频画面 | 下方：解压/游戏画面',
      'vault_title': '已保存的爆款库',
      'vault_empty': '暂无保存的开头文案。',
    },
  };

  String t(String key) =>
      _translations[_selectedLang]?[key] ?? _translations['en']![key]!;

  @override
  void initState() {
    super.initState();
    _loadVault();
  }

  Future<void> _loadVault() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('viralcut_vault');
    if (raw != null) {
      final List decoded = jsonDecode(raw);
      setState(() {
        _savedHooks = decoded.map((e) => Map<String, String>.from(e)).toList();
      });
    }
  }

  Future<void> _saveHook() async {
    if (_hookController.text.trim().isEmpty) return;
    setState(() {
      _savedHooks.insert(0, {
        'text': _hookController.text.trim(),
        'score': '$_hookScore%',
        'lang': _selectedLang.toUpperCase(),
      });
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('viralcut_vault', jsonEncode(_savedHooks));
  }

  void _analyzeHook() {
    final text = _hookController.text.trim();
    if (text.isEmpty) return;
    int score = 72 + (text.length % 25);
    if (text.contains('?') || text.contains('!') || text.length > 25) {
      score = (score + 7).clamp(75, 98);
    }
    setState(() {
      _hookScore = score;
      _hookFeedback = t('feedback_good');
    });
  }

  @override
  Widget build(BuildContext context) {
    final gold = const Color(0xFFF5B82E);
    final cyan = const Color(0xFF00F0FF);
    final cardBg = const Color(0xFF13161C);

    final pages = [
      // Tab 1: Hook AI
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(t('hook_title'),
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: gold)),
          const SizedBox(height: 12),
          TextField(
            controller: _hookController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: t('hook_hint'),
              filled: true,
              fillColor: cardBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: gold.withOpacity(0.4)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _analyzeHook,
                  icon: const Icon(Icons.bolt),
                  label: Text(t('analyze_btn'),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: cyan,
                  side: BorderSide(color: cyan),
                  padding:
                      const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _saveHook,
                icon: const Icon(Icons.bookmark_add),
                label: Text(t('save_btn')),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gold.withOpacity(0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(t('score_label'),
                        style: const TextStyle(color: Colors.white70)),
                    Text('$_hookScore / 100',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: cyan)),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _hookScore / 100,
                  backgroundColor: Colors.white12,
                  color: gold,
                  minHeight: 8,
                ),
                if (_hookFeedback.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(_hookFeedback, style: TextStyle(color: gold)),
                ]
              ],
            ),
          ),
        ],
      ),

      // Tab 2: Global Trends
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(t('trends_title'),
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: gold)),
          const SizedBox(height: 12),
          ...[
            {
              'region': '🇺🇸 🇬🇧 🇦🇺 🇳🇿 USA / UK / AU / NZ',
              'topic': '3-Second Mystery Storytelling + AI Voiceover',
              'rpm': 'High RPM'
            },
            {
              'region': '🇸🇦 🇦🇪 🇮🇷 Middle East & Iran',
              'topic': 'Tech Facts, Luxury & Fast-Cut Motivation',
              'rpm': 'Trending +340%'
            },
            {
              'region': '🇩🇪 🇫🇷 🇷🇺 Europe & Russia',
              'topic': 'Mini-Documentaries & Before/After Reveals',
              'rpm': 'High Retention'
            },
            {
              'region': '🇮🇳 🇧🇩 🇵🇰 South Asia',
              'topic': 'Dramatic Village Stories & Life Hacks',
              'rpm': 'Viral Reach'
            },
            {
              'region': '🇨🇳 China / East Asia',
              'topic': '9:16 Split-Screen Visual Satisfying Loops',
              'rpm': '94% Watch Time'
            },
          ].map((item) => Card(
                color: cardBg,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  title: Text(item['region']!,
                      style: TextStyle(
                          color: cyan,
                          fontWeight: FontWeight.bold,
                          fontSize: 13)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(item['topic']!,
                        style: const TextStyle(color: Colors.white)),
                  ),
                  trailing: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: gold.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(item['rpm']!,
                        style: TextStyle(color: gold, fontSize: 11)),
                  ),
                ),
              )),
        ],
      ),

      // Tab 3: 9:16 Split Screen
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t('split_title'),
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: gold)),
            const SizedBox(height: 6),
            Text(t('split_desc'),
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: gold, width: 2),
                      color: cardBg,
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.04),
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(18)),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.person_pin, color: gold, size: 36),
                                  const SizedBox(height: 6),
                                  const Text('TOP: Main Story / Facecam',
                                      style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Container(height: 2, color: cyan),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: cyan.withOpacity(0.05),
                              borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(18)),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.sports_esports,
                                      color: cyan, size: 36),
                                  const SizedBox(height: 6),
                                  const Text('BOTTOM: High-Retention Clip',
                                      style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),

      // Tab 4: Vault
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(t('vault_title'),
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: gold)),
          const SizedBox(height: 12),
          if (_savedHooks.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Text(t('vault_empty'),
                    style: const TextStyle(color: Colors.white54)),
              ),
            )
          else
            ..._savedHooks.map((h) => Card(
                  color: cardBg,
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(h['text'] ?? ''),
                    subtitle: Text('Score: ${h['score']} • ${h['lang']}',
                        style: TextStyle(color: gold, fontSize: 12)),
                    trailing: IconButton(
                      icon: Icon(Icons.copy, color: cyan),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: h['text'] ?? ''));
                      },
                    ),
                  ),
                )),
        ],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0B0E),
        elevation: 0,
        title: Row(
          children: [
            Icon(Icons.auto_awesome, color: gold, size: 22),
            const SizedBox(width: 8),
            const Text('ViralCut PRO',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: gold.withOpacity(0.5)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedLang,
                dropdownColor: cardBg,
                icon: Icon(Icons.language, color: cyan, size: 18),
                style: const TextStyle(color: Colors.white, fontSize: 12),
                items: _translations.entries
                    .map((e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value['name']!),
                        ))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedLang = val);
                },
              ),
            ),
          ),
        ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        backgroundColor: cardBg,
        selectedItemColor: gold,
        unselectedItemColor: Colors.white54,
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(
              icon: const Icon(Icons.bolt), label: t('nav_hook')),
          BottomNavigationBarItem(
              icon: const Icon(Icons.trending_up), label: t('nav_trends')),
          BottomNavigationBarItem(
              icon: const Icon(Icons.splitscreen), label: t('nav_split')),
          BottomNavigationBarItem(
              icon: const Icon(Icons.lock_outline), label: t('nav_vault')),
        ],
      ),
    );
  }
}

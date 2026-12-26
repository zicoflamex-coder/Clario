import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'alarm.dart';
import 'core.dart';
import 'native.dart';
import 'secrets.dart';

// ───────────────────────── تنظیمات و سرویس هوش مصنوعی ─────────────────────────
const aiModels = [
  'deepseek-v4.1-flash-free',
  'deepseek-v4-flash-0731-free',
  'glm-5.3-flash-free',
  'glm-5.3-free',
  'gemini-3.8-flash-free',
  'gpt-6.1-sol-free',
];

class AiException implements Exception {
  AiException(this.msg);
  final String msg;
  @override
  String toString() => msg;
}

class AiReply {
  AiReply(this.text, this.via);
  final String text;
  final String via;
}

class _Cand {
  _Cand(this.name, this.kind, this.base, this.key, this.model);
  final String name;
  final String kind; // oai | vertex
  final String base;
  final String key;
  final String model;
  String get label => '$name • $model';
}

String aiKey() => (prefs.getString('ai_key') ?? '').trim();

String aiBase() {
  final b = (prefs.getString('ai_base') ?? '').trim();
  if (b.isEmpty) return 'https://api.beatapi.io/v1';
  return b.replaceAll(RegExp(r'/+$'), '');
}

String aiProvider() => prefs.getString('ai_provider') ?? 'auto';

List<_Cand> aiCandidates() {
  final p = aiProvider();
  final custom = (prefs.getString('ai_model') ?? '').trim();
  const geminiOai = 'https://generativelanguage.googleapis.com/v1beta/openai';
  final all = <_Cand>[];
  if (kGroqKey.isNotEmpty) {
    all.add(_Cand('Groq', 'oai', 'https://api.groq.com/openai/v1', kGroqKey, 'llama-3.3-70b-versatile'));
    all.add(_Cand('Groq', 'oai', 'https://api.groq.com/openai/v1', kGroqKey, 'llama-3.1-8b-instant'));
  }
  if (kGeminiKey.isNotEmpty) {
    all.add(_Cand('Gemini', 'oai', geminiOai, kGeminiKey, 'gemini-2.5-flash'));
    all.add(_Cand('Gemini', 'vertex', 'https://aiplatform.googleapis.com/v1', kGeminiKey, 'gemini-2.5-flash'));
    all.add(_Cand('Gemini', 'oai', geminiOai, kGeminiKey, 'gemini-2.0-flash'));
  }
  if (aiKey().isNotEmpty) {
    all.add(_Cand('BeatAPI', 'oai', aiBase(), aiKey(),
        (p == 'beat' && custom.isNotEmpty) ? custom : aiModels.first));
  }
  var out = all;
  if (p == 'groq') out = all.where((c) => c.name == 'Groq').toList();
  if (p == 'gemini') out = all.where((c) => c.name == 'Gemini').toList();
  if (p == 'beat') out = all.where((c) => c.name == 'BeatAPI').toList();
  if (custom.isNotEmpty && (p == 'groq' || p == 'gemini') && out.isNotEmpty) {
    final f = out.first;
    out = [_Cand(f.name, f.kind, f.base, f.key, custom), ...out];
  }
  return out;
}

bool aiReady() => aiCandidates().isNotEmpty;

String aiLabel() {
  final c = aiCandidates();
  if (c.isEmpty) return 'بدون کلید';
  return aiProvider() == 'auto' ? 'خودکار • ${c.first.name}' : c.first.label;
}

String aiContext() {
  final n = DateTime.now();
  final b = StringBuffer();
  b.writeln('امروز: ${wDay(n)} ${jStr(n)} (${dk(n)}) ساعت ${two(n.hour)}:${two(n.minute)}');
  final pend = store.tasks.where((t) => t['done'] != true).take(15).toList();
  if (pend.isEmpty) {
    b.writeln('کارهای انجام نشده: ندارد');
  } else {
    b.writeln('کارهای انجام نشده:');
    for (final t in pend) {
      final due = (t['due'] as String?) ?? '';
      final p = ['کم', 'متوسط', 'زیاد'][(t['prio'] is int ? t['prio'] as int : 1).clamp(0, 2).toInt()];
      b.writeln('- ${t['title']}${due.isNotEmpty ? ' (موعد $due)' : ''} [اولویت $p]');
    }
  }
  if (store.habits.isNotEmpty) {
    final today = dk(n);
    b.writeln('عادت ها:');
    for (final h in store.habits.take(8)) {
      final on = (h['days'] as List).contains(today);
      b.writeln('- ${h['name']} (${on ? 'امروز انجام شده' : 'امروز انجام نشده'})');
    }
  }
  final ev = store.events.toList()
    ..sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
  final up = ev.where((e) => !DateTime.parse(e['date'] as String).isBefore(dayOnly(n))).take(3);
  if (up.isNotEmpty) {
    b.writeln('رویدادهای نزدیک:');
    for (final e in up) {
      b.writeln('- ${e['title']} (${e['date']})');
    }
  }
  return b.toString();
}

String aiSystem() =>
    'تو «Ai»، دستیار مرکزی Clario هستی؛ یک دستیار اجرایی برای برنامه‌ریزی، بهره‌وری و مدیریت زندگی روزمره. '
    'همیشه فارسی روان و دقیق جواب بده، مگر اینکه کاربر زبان دیگری بخواهد. '
    'پاسخ را با توجه به داده‌های واقعی موجود در زمینه کاربر تنظیم کن و هیچ کار، رویداد، عادت، مبلغ یا موعدی را جعل نکن. '
    'در برنامه‌ریزی روزانه ابتدا کارهای دارای موعد نزدیک یا گذشته را بررسی کن؛ سپس اولویت، زمان تقریبی و وابستگی کارها را شفاف کن. '
    'اگر اطلاعات کافی نیست، فرض مهم را صریح بگو یا فقط یک سؤال ضروری بپرس. '
    'پیشنهادها را از داده‌های ثبت‌شده جدا نگه دار. هرگز ادعا نکن کاری در Clario ثبت، ویرایش یا حذف شده مگر اینکه خود برنامه آن عملیات را انجام داده باشد. '
    'برای ثبت کار، یک عنوان کوتاه و مستقل پیشنهاد بده؛ ثبت نهایی با تأیید کاربر و دکمه داخل برنامه انجام می‌شود. '
    'برای تصمیم‌های مالی، پزشکی یا حقوقی حکم قطعی نده؛ محدودیت اطلاعات و عدم قطعیت را روشن کن. '
    'پاسخ‌ها را عملی، اولویت‌بندی‌شده و متناسب با صفحه موبایل نگه دار؛ از کلی‌گویی و فهرست‌های طولانی پرهیز کن. '
    'اطلاعات زیر snapshot فعلی Clario است؛ فقط بخش مرتبط را استفاده کن و آن را به‌عنوان داده قطعیِ به‌روزتر از زمان ثبت فرض نکن:\\n${aiContext()}';

AiException _httpErr(int code, String body) {
  if (code == 401) return AiException('کلید نامعتبره (۴۰۱).');
  if (code == 402) return AiException('اعتبار تموم شده (۴۰۲).');
  if (code == 403) return AiException('دسترسی نیست (۴۰۳).');
  if (code == 404) return AiException('مدل پیدا نشد (۴۰۴).');
  if (code == 429) return AiException('محدودیت تعداد درخواست (۴۲۹). یه کم صبر کن.');
  if (code >= 500) return AiException('سرور مشکل داره ($code).');
  var detail = '';
  try {
    final j = jsonDecode(body);
    detail = ((j['error'] is Map ? j['error']['message'] : j['error']) ?? j['message'] ?? '').toString();
  } catch (_) {}
  return AiException('خطا ($code) ${detail.length > 120 ? detail.substring(0, 120) : detail}');
}

Future<String> _callOai(_Cand c, List<Map<String, String>> messages) async {
  final client = HttpClient()..connectionTimeout = Duration(seconds: 15);
  try {
    final req = await client.postUrl(Uri.parse('${c.base}/chat/completions'));
    req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${c.key}');
    req.add(utf8.encode(jsonEncode({
      'model': c.model,
      'messages': messages,
      'temperature': 0.7,
      'max_tokens': 900,
    })));
    final res = await req.close().timeout(Duration(seconds: 60));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) throw _httpErr(res.statusCode, body);
    final j = jsonDecode(body) as Map<String, dynamic>;
    final ch = (j['choices'] as List?) ?? [];
    if (ch.isEmpty) throw AiException('پاسخ خالی بود.');
    final msg = (ch[0] as Map)['message'] as Map?;
    var t = (msg?['content'] ?? '').toString();
    t = t.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').trim();
    if (t.isEmpty) t = (msg?['reasoning_content'] ?? '').toString().trim();
    if (t.isEmpty) throw AiException('پاسخ خالی بود.');
    return t;
  } finally {
    client.close();
  }
}

Future<String> _callVertex(_Cand c, List<Map<String, String>> messages) async {
  final client = HttpClient()..connectionTimeout = Duration(seconds: 15);
  try {
    final uri = Uri.parse(
        '${c.base}/publishers/google/models/${c.model}:generateContent?key=${c.key}');
    final req = await client.postUrl(uri);
    req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
    final sys = messages.where((m) => m['role'] == 'system').map((m) => m['content']).join('\n');
    final contents = [
      for (final m in messages)
        if (m['role'] != 'system')
          {
            'role': m['role'] == 'assistant' ? 'model' : 'user',
            'parts': [
              {'text': m['content']}
            ],
          }
    ];
    req.add(utf8.encode(jsonEncode({
      if (sys.isNotEmpty)
        'systemInstruction': {
          'parts': [
            {'text': sys}
          ]
        },
      'contents': contents,
      'generationConfig': {'temperature': 0.7, 'maxOutputTokens': 900},
    })));
    final res = await req.close().timeout(Duration(seconds: 60));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) throw _httpErr(res.statusCode, body);
    final j = jsonDecode(body) as Map<String, dynamic>;
    final cs = (j['candidates'] as List?) ?? [];
    if (cs.isEmpty) throw AiException('پاسخ خالی بود.');
    final parts = ((cs[0] as Map)['content'] as Map?)?['parts'] as List? ?? [];
    final t = parts.map((p) => (p as Map)['text'] ?? '').join().toString().trim();
    if (t.isEmpty) throw AiException('پاسخ خالی بود.');
    return t;
  } finally {
    client.close();
  }
}

// تلاش به ترتیب: Groq ← Gemini ← BeatAPI (اگه یکی خطا بده یا محدود بشه، بعدی)
Future<AiReply> aiAsk(List<Map<String, String>> messages) async {
  final cands = aiCandidates();
  if (cands.isEmpty) {
    throw AiException('هیچ سرویس هوش مصنوعی ای فعال نیست. تو تنظیمات Ai یه کلید وارد کن.');
  }
  var last = '';
  for (final c in cands) {
    try {
      final t = c.kind == 'vertex'
          ? await _callVertex(c, messages)
          : await _callOai(c, messages);
      return AiReply(t, c.label);
    } on AiException catch (e) {
      last = '${c.name}: ${e.msg}';
    } on TimeoutException {
      last = '${c.name}: پاسخی نیومد (تایم اوت).';
    } on SocketException {
      last = 'اینترنت وصل نیست.';
      break;
    } on HandshakeException {
      last = 'اتصال امن برقرار نشد؛ اینترنت یا VPN رو چک کن.';
      break;
    } catch (e) {
      last = '${c.name}: $e';
    }
  }
  throw AiException(cands.length > 1 ? 'هیچ کدوم از سرویس ها جواب ندادن. آخرین خطا: $last' : last);
}

// ───────────────────────── دکمه ی گرد Ai (وسط نوار پایین) ─────────────────────────
class AiButton extends StatelessWidget {
  AiButton({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => AiPage())),
      child: Container(
        width: 74,
        height: 74,
        padding: EdgeInsets.all(6),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withAlpha(isDark ? 36 : 150),
          border: Border.all(color: Colors.white.withAlpha(isDark ? 90 : 220), width: 1.5),
          boxShadow: [
            BoxShadow(color: Color(0x662F7BFF), blurRadius: 24, offset: Offset(0, 8)),
          ],
        ),
        child: ClipOval(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF86B9FF), Color(0xFF2F7BFF)],
              ),
              border: Border.all(color: Colors.white.withAlpha(200), width: 1.4),
              shape: BoxShape.circle,
            ),
            child: Stack(alignment: Alignment.center, children: [
              Positioned(
                top: 6,
                left: 10,
                child: Container(
                  width: 28,
                  height: 14,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white.withAlpha(75),
                  ),
                ),
              ),
              Text('Ai',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: .5)),
              Positioned(
                top: 7,
                right: 9,
                child: AppIcon('sparkle',
                    size: 13, color: Colors.white, fill: Colors.white.withAlpha(190)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── تنظیمات سرویس هوش مصنوعی ─────────────────────────
void showAiSettings(BuildContext context, {VoidCallback? onDone}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: kSurface,
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (_) => Directionality(
        textDirection: TextDirection.rtl, child: AiSettingsSheet(onDone: onDone)),
  );
}

class AiSettingsSheet extends StatefulWidget {
  AiSettingsSheet({super.key, this.onDone});
  final VoidCallback? onDone;
  @override
  State<AiSettingsSheet> createState() => _AiSettingsSheetState();
}

class _AiSettingsSheetState extends State<AiSettingsSheet> {
  late final TextEditingController keyC = TextEditingController(text: aiKey());
  late final TextEditingController modelC =
      TextEditingController(text: (prefs.getString('ai_model') ?? '').trim());
  late String provider = aiProvider();
  bool hide = true;
  bool testing = false;
  String? status;
  bool ok = false;

  static const providers = [
    ('auto', 'خودکار (پیشنهادی)'),
    ('groq', 'Groq'),
    ('gemini', 'Gemini'),
    ('beat', 'BeatAPI'),
  ];

  @override
  void dispose() {
    keyC.dispose();
    modelC.dispose();
    super.dispose();
  }

  Future<void> save() async {
    await prefs.setString('ai_provider', provider);
    await prefs.setString('ai_model', modelC.text.trim());
    await prefs.setString('ai_key', keyC.text.trim());
  }

  Future<void> test() async {
    await save();
    setState(() {
      testing = true;
      status = null;
    });
    try {
      final r = await aiAsk([
        {'role': 'user', 'content': 'فقط بنویس: سلام'}
      ]);
      ok = true;
      status = 'اتصال موفق بود ✅\n${r.via}\nپاسخ: ${r.text.length > 60 ? r.text.substring(0, 60) : r.text}';
    } on AiException catch (e) {
      ok = false;
      status = e.msg;
    }
    if (mounted) setState(() => testing = false);
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration dec(String l, {Widget? suffix}) => InputDecoration(
          labelText: l,
          suffixIcon: suffix,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 22, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('تنظیمات هوش مصنوعی (Ai)',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        SizedBox(height: 6),
        Text(
            'حالت «خودکار» اول از Groq استفاده می کنه و اگه محدود شد یا خطا داد، خودش می ره سراغ Gemini و بعد BeatAPI.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kSub, fontWeight: FontWeight.w600, fontSize: 12.5, height: 1.7)),
        SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in providers)
            GestureDetector(
              onTap: () => setState(() => provider = p.$1),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: provider == p.$1 ? kAccent : kAccent.withAlpha(25),
                ),
                child: Text(p.$2,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: provider == p.$1 ? Colors.white : kInk)),
              ),
            ),
        ]),
        SizedBox(height: 14),
        TextField(
          controller: modelC,
          textDirection: TextDirection.ltr,
          decoration: dec('اسم مدل (اختیاری؛ خالی = پیش فرض)'),
        ),
        SizedBox(height: 12),
        TextField(
          controller: keyC,
          obscureText: hide,
          textDirection: TextDirection.ltr,
          decoration: dec('کلید BeatAPI (اختیاری)',
              suffix: IconButton(
                  onPressed: () => setState(() => hide = !hide),
                  icon: Icon(hide ? Icons.visibility_rounded : Icons.visibility_off_rounded))),
        ),
        if (status != null)
          Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(status!,
                style: TextStyle(
                    color: ok ? Color(0xFF1FA67A) : kDanger,
                    fontWeight: FontWeight.w800,
                    height: 1.7)),
          ),
        SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
          GBtn('ذخیره', () async {
            await save();
            widget.onDone?.call();
            if (context.mounted) Navigator.pop(context);
          }, primary: true),
          GBtn(testing ? 'در حال تست…' : 'تست اتصال', testing ? null : test),
        ]),
      ]),
    );
  }
}

// ───────────────────────── صفحه ی گفتگوی Ai ─────────────────────────
class AiPage extends StatefulWidget {
  AiPage({super.key});
  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final ctl = TextEditingController();
  final sc = ScrollController();
  List<Map<String, String>> msgs = [];
  bool loading = false;

  static const suggestions = [
    'برنامه ی امروزم رو بچین',
    'مهم ترین کارهام کدومان؟',
    'یه ایده برای عادت جدید بده',
    'یه جمله انگیزشی بگو',
  ];

  @override
  void initState() {
    super.initState();
    final s = prefs.getString('ai_chat');
    if (s != null) {
      try {
        msgs = (jsonDecode(s) as List)
            .map((e) => Map<String, String>.from(e as Map))
            .toList();
      } catch (_) {}
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => toBottom());
  }

  @override
  void dispose() {
    ctl.dispose();
    sc.dispose();
    super.dispose();
  }

  void toBottom() {
    if (!sc.hasClients) return;
    sc.animateTo(sc.position.maxScrollExtent,
        duration: Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void persist() {
    final keep = msgs.where((m) => m['r'] != 'error').toList();
    final cut = keep.length > 40 ? keep.sublist(keep.length - 40) : keep;
    prefs.setString('ai_chat', jsonEncode(cut));
  }

  Future<void> send([String? preset]) async {
    final t = (preset ?? ctl.text).trim();
    if (t.isEmpty || loading) return;
    ctl.clear();
    setState(() {
      msgs.add({'r': 'user', 't': t});
      loading = true;
    });
    persist();
    WidgetsBinding.instance.addPostFrameCallback((_) => toBottom());
    try {
      final hist = msgs.where((m) => m['r'] == 'user' || m['r'] == 'assistant').toList();
      final last = hist.length > 12 ? hist.sublist(hist.length - 12) : hist;
      final payload = <Map<String, String>>[
        {'role': 'system', 'content': aiSystem()},
        ...last.map((m) => {'role': m['r']!, 'content': m['t']!}),
      ];
      final reply = await aiAsk(payload);
      msgs.add({'r': 'assistant', 't': reply.text, 'v': reply.via});
    } on AiException catch (e) {
      msgs.add({'r': 'error', 't': e.msg});
    }
    if (!mounted) return;
    setState(() => loading = false);
    persist();
    WidgetsBinding.instance.addPostFrameCallback((_) => toBottom());
  }

  void addTask(String text) {
    var line = text
        .split('\n')
        .map((e) => e.replaceAll(RegExp(r'[#*>\-•]+'), '').trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => text.trim());
    if (line.length > 70) line = line.substring(0, 70);
    store.tasks.insert(0, {
      'id': newId(),
      'title': line,
      'note': text,
      'done': false,
      'prio': 1,
      'due': '',
      'check': [],
      'cat': 0,
      'alarm': false,
      'at': '',
    });
    store.save();
    toast(context, 'به کارها اضافه شد ✅');
  }

  Widget bubble(Map<String, String> m) {
    final role = m['r'];
    final text = m['t'] ?? '';
    final maxW = MediaQuery.of(context).size.width * .84;
    if (role == 'user') {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxW),
          margin: EdgeInsets.only(bottom: 10, left: 40),
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(colors: [Color(0xFF6EA8FF), Color(0xFF2F7BFF)]),
          ),
          child: SelectableText(text,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, height: 1.7)),
        ),
      );
    }
    if (role == 'error') {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxW),
          margin: EdgeInsets.only(bottom: 10, right: 40),
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: kDanger.withAlpha(35),
            border: Border.all(color: kDanger.withAlpha(120)),
          ),
          child: Text(text, style: TextStyle(color: kDanger, fontWeight: FontWeight.w800, height: 1.7)),
        ),
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxW),
        margin: EdgeInsets.only(bottom: 10, right: 40),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Glass(
            radius: 20,
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: SelectableText(text,
                style: TextStyle(fontWeight: FontWeight.w700, height: 1.8)),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (mounted) toast(context, 'کپی شد');
              },
              icon: Icon(Icons.copy_rounded, size: 18, color: kSub),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => addTask(text),
              icon: Icon(Icons.add_task_rounded, size: 20, color: kAccent),
            ),
            Text('افزودن به کارها',
                style: TextStyle(color: kAccent, fontSize: 11.5, fontWeight: FontWeight.w800)),
            if ((m['v'] ?? '').isNotEmpty)
              Flexible(
                child: Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: Text(m['v']!,
                      textDirection: TextDirection.ltr,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: kSub, fontSize: 10.5)),
                ),
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasKey = aiReady();
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(child: Backdrop()),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: EdgeInsets.fromLTRB(14, 8, 14, 6),
              child: Glass(
                radius: 30,
                padding: EdgeInsets.fromLTRB(8, 8, 8, 8),
                child: Row(children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.arrow_back_rounded, color: kInk)),
                  ),
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [Color(0xFF86B9FF), Color(0xFF2F7BFF)]),
                    ),
                    child: Text('Ai',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('دستیار هوشمند Clario',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      Text(aiLabel(),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(color: kSub, fontSize: 11.5, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  GestureDetector(
                    onTap: () => showAiSettings(context, onDone: () => setState(() {})),
                    child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.tune_rounded, color: kAccent)),
                  ),
                  GestureDetector(
                    onTap: () async {
                      if (msgs.isEmpty) return;
                      if (await confirm(context, 'همه ی گفتگو پاک بشه؟')) {
                        setState(() => msgs.clear());
                        prefs.remove('ai_chat');
                      }
                    },
                    child: Padding(
                        padding: EdgeInsets.all(8),
                        child: AppIcon('trash', size: 22, color: kDanger)),
                  ),
                ]),
              ),
            ),
            Expanded(
              child: !hasKey
                  ? ListView(padding: EdgeInsets.all(18), children: [
                      Glass(
                        padding: EdgeInsets.all(22),
                        child: Column(children: [
                          ClarioMascot(size: 110),
                          SizedBox(height: 12),
                          Text('سلام! من Ai هستم 👋',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                          SizedBox(height: 8),
                          Text(
                              'برای شروع یه کلید API رایگان از beatapi.io بگیر و تو تنظیمات وارد کن. بعد می تونی ازم بخوای روزت رو برنامه ریزی کنم، کارهات رو اولویت بندی کنم و کلی چیز دیگه.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: kSub, fontWeight: FontWeight.w700, height: 1.9)),
                          SizedBox(height: 16),
                          Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                            GBtn('وارد کردن کلید', () => showAiSettings(context, onDone: () => setState(() {})),
                                primary: true),
                            GBtn('ساخت کلید رایگان', () => Native.openUrl('https://beatapi.io')),
                          ]),
                        ]),
                      ),
                    ])
                  : ListView(
                      controller: sc,
                      padding: EdgeInsets.fromLTRB(14, 8, 14, 10),
                      children: [
                        if (msgs.isEmpty)
                          Padding(
                            padding: EdgeInsets.only(top: 20, bottom: 14),
                            child: Column(children: [
                              ClarioMascot(size: 100),
                              SizedBox(height: 10),
                              Text('چی کمکت کنم؟',
                                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                              SizedBox(height: 14),
                              Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                                for (final s in suggestions)
                                  GestureDetector(
                                    onTap: () => send(s),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        color: kAccent.withAlpha(26),
                                        border: Border.all(color: kAccent.withAlpha(70)),
                                      ),
                                      child: Text(s,
                                          style: TextStyle(color: kAccent, fontWeight: FontWeight.w800, fontSize: 13)),
                                    ),
                                  ),
                              ]),
                            ]),
                          ),
                        for (final m in msgs) bubble(m),
                        if (loading)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: EdgeInsets.only(bottom: 10, right: 40),
                              child: Glass(
                                radius: 20,
                                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2)),
                                  SizedBox(width: 10),
                                  Text('در حال فکر کردن…',
                                      style: TextStyle(color: kSub, fontWeight: FontWeight.w700)),
                                ]),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            if (hasKey)
              Padding(
                padding: EdgeInsets.fromLTRB(14, 4, 14, 12),
                child: Glass(
                  radius: 30,
                  padding: EdgeInsets.fromLTRB(16, 4, 8, 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: TextField(
                        controller: ctl,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                            hintText: 'پیامت رو بنویس…', border: InputBorder.none),
                      ),
                    ),
                    GestureDetector(
                      onTap: loading ? null : () => send(),
                      child: Container(
                        width: 46,
                        height: 46,
                        margin: EdgeInsets.only(bottom: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                              colors: loading
                                  ? [kSub.withAlpha(120), kSub.withAlpha(120)]
                                  : [Color(0xFF6EA8FF), Color(0xFF2F7BFF)]),
                        ),
                        child: Transform.flip(
                          flipX: true,
                          child: Icon(Icons.send_rounded, color: Colors.white, size: 22),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

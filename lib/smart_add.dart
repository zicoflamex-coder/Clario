import 'dart:convert';
import 'package:flutter/material.dart';
import 'ai.dart';
import 'alarm.dart';
import 'core.dart';
import 'task_utils.dart';

const _smartCategories = ['شخصی', 'کار', 'مطالعه', 'خرید', 'سلامت', 'سفر'];
const _smartPriorities = ['پایین', 'متوسط', 'بالا'];

void showSmartAdd(BuildContext context) {
  showModalBottomSheet(
    context: context, isScrollControlled: true, backgroundColor: kSurface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (_) => Directionality(textDirection: TextDirection.rtl, child: SmartAddSheet()),
  );
}

class SmartAddSheet extends StatefulWidget {
  SmartAddSheet({super.key});
  @override
  State<SmartAddSheet> createState() => _SmartAddSheetState();
}

class _SmartAddSheetState extends State<SmartAddSheet> {
  final input = TextEditingController();
  final title = TextEditingController();
  final note = TextEditingController();
  final due = TextEditingController();
  bool loading = false;
  bool preview = false;
  String? error;
  int priority = 1;
  int category = 0;

  @override
  void dispose() { input.dispose(); title.dispose(); note.dispose(); due.dispose(); super.dispose(); }

  String _jsonOnly(String value) {
    final s = value.trim();
    final start = s.indexOf('{'), end = s.lastIndexOf('}');
    if (start < 0 || end <= start) throw FormatException('پاسخ JSON معتبر نبود');
    return s.substring(start, end + 1);
  }

  Future<void> generate() async {
    if (input.text.trim().isEmpty || loading) return;
    if (!aiReady()) { setState(() => error = 'ابتدا سرویس هوش مصنوعی را در تنظیمات فعال کن.'); return; }
    setState(() { loading = true; error = null; preview = false; });
    try {
      final reply = await aiAsk([
        {'role': 'system', 'content': 'متن فارسی را به پیشنهاد ثبت یک کار تبدیل کن. فقط JSON با کلیدهای title, note, priority, category, due برگردان. title رشته ضروری، note رشته، priority عدد 0 تا 2، category عدد 0 تا 5، due تاریخ میلادی YYYY-MM-DD یا رشته خالی. موعد را فقط از تاریخ صریح یا تاریخ نسبی کاملاً روشن استخراج کن؛ در غیر این صورت خالی بگذار. هیچ آلارم، هزینه، مکان یا چک‌لیستی نساز. امروز ${dk(DateTime.now())} است.'},
        {'role': 'user', 'content': input.text.trim()},
      ]);
      if (!mounted) return;
      final data = jsonDecode(_jsonOnly(reply.text)) as Map<String, dynamic>;
      final proposedTitle = (data['title'] ?? '').toString().trim();
      if (proposedTitle.isEmpty) throw FormatException('عنوان کار تشخیص داده نشد.');
      final proposedDue = (data['due'] ?? '').toString().trim();
      if (proposedDue.isNotEmpty && !isValidIsoDate(proposedDue)) {
        throw FormatException('تاریخ پیشنهادی معتبر نیست.');
      }
      title.text = proposedTitle;
      note.text = (data['note'] ?? '').toString();
      due.text = proposedDue;
      priority = (data['priority'] is num ? (data['priority'] as num).toInt() : 1).clamp(0, 2).toInt();
      category = (data['category'] is num ? (data['category'] as num).toInt() : 0).clamp(0, 5).toInt();
      setState(() => preview = true);
    } catch (e) {
      if (mounted) setState(() => error = 'ساخت پیشنهاد ناموفق بود: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void save() {
    final name = title.text.trim(), date = due.text.trim();
    if (name.isEmpty) { setState(() => error = 'عنوان کار را وارد کن.'); return; }
    if (date.isNotEmpty && !isValidIsoDate(date)) {
      setState(() => error = 'تاریخ باید به شکل YYYY-MM-DD باشد.'); return;
    }
    final task = <String, dynamic>{
      'id': newId(), 'done': false, 'title': name, 'note': note.text.trim(),
      'prio': priority, 'cat': category, 'due': date,
      'check': <Map<String, dynamic>>[], 'files': <Map<String, dynamic>>[],
      'loc': '', 'cost': '', 'alarm': false, 'at': '',
    };
    store.tasks.insert(0, task);
    store.save();
    syncTaskAlarm(task);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('کار «$name» ثبت شد.')));
  }

  InputDecoration dec(String label, {String? hint}) => InputDecoration(
    labelText: label, hintText: hint, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.auto_awesome_rounded, color: kAccent), SizedBox(width: 8),
          Expanded(child: Text('ثبت هوشمند کار', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
          IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded)),
        ]),
        Text('متن را طبیعی بنویس؛ قبل از ذخیره، پیشنهاد را بررسی و اصلاح می‌کنی.', style: TextStyle(color: kSub, height: 1.6)),
        SizedBox(height: 4),
        Text('برای تحلیل، متن درخواست به سرویس هوش مصنوعی انتخاب‌شده ارسال می‌شود.', style: TextStyle(color: kSub, fontSize: 11, height: 1.5)),
        SizedBox(height: 12),
        TextField(controller: input, minLines: 2, maxLines: 4, maxLength: 1000, decoration: dec('چه کاری باید انجام شود؟', hint: 'مثلاً فردا با علی تماس بگیر و درباره پروژه صحبت کن')),
        SizedBox(height: 12),
        SizedBox(height: 48, child: FilledButton.icon(
          onPressed: loading ? null : generate,
          icon: loading ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Icon(Icons.auto_awesome_rounded),
          label: Text(loading ? 'در حال تحلیل متن…' : 'ساخت پیشنهاد'),
        )),
        if (error != null) ...[SizedBox(height: 10), Text(error!, style: TextStyle(color: kDanger))],
        if (preview) ...[
          SizedBox(height: 18), Divider(),
          Text('پیش‌نمایش قابل ویرایش', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          SizedBox(height: 10), TextField(controller: title, decoration: dec('عنوان کار')),
          SizedBox(height: 10), TextField(controller: note, minLines: 2, maxLines: 4, decoration: dec('توضیحات')),
          SizedBox(height: 10),
          DropdownButtonFormField<int>(
            value: priority, decoration: dec('اولویت'),
            items: [for (var i = 0; i < _smartPriorities.length; i++) DropdownMenuItem(value: i, child: Text(_smartPriorities[i]))],
            onChanged: (v) => setState(() => priority = v ?? 1),
          ),
          SizedBox(height: 10),
          DropdownButtonFormField<int>(
            value: category, decoration: dec('دسته‌بندی'),
            items: [for (var i = 0; i < _smartCategories.length; i++) DropdownMenuItem(value: i, child: Text(_smartCategories[i]))],
            onChanged: (v) => setState(() => category = v ?? 0),
          ),
          SizedBox(height: 10), TextField(controller: due, keyboardType: TextInputType.datetime, decoration: dec('موعد (اختیاری)', hint: 'YYYY-MM-DD')),
          SizedBox(height: 14), SizedBox(height: 48, child: FilledButton.icon(onPressed: save, icon: Icon(Icons.check_rounded), label: Text('تأیید و ثبت کار'))),
        ],
      ]),
    ),
  );
}

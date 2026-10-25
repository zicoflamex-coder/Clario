import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'alarm.dart';
import 'core.dart';
import 'native.dart';
import 'secrets.dart';

// ───────────────────────── تنظیمات و سرویس هوش مصنوعی ───────────────────────
const aiModels = [
  'deepseek-v4.1-flash-free',
  'deepseek-v4-flash-0731-free',
  'glm-5.3-flash-free',
  'glm-5.3-free',
  'gemini-3.8-flash-free',
  'gpt-6.1-sol-free',
];

const String geminiOai = 'https://generativelanguage.googleapis.com/v1beta/openai';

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
